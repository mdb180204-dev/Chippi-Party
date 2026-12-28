const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue, FieldPath } = require('firebase-admin/firestore');
const { normalizePublicIdentifier, assertActive, isActiveUserIdRegistryEntry } = require('./identity_utils');

const db = getFirestore();
const ASSIGNABLE_ROLES = ['User', 'Manager', 'Super Admin', 'Admin', 'BD', 'Agency', 'Host', 'Seller'];

async function assertOwner(uid) {
  await assertActive(uid);
  const snap = await db.collection('platformRoles').doc(uid).get();
  if (String(snap.data()?.role || '').toLowerCase() !== 'owner') {
    throw new HttpsError('permission-denied', 'Only the Owner can manage platform roles and account bans.');
  }
}

async function resolveUser(publicId) {
  const id = normalizePublicIdentifier(publicId, 'User ID');
  const snap = await db.collection('userIds').doc(id).get();
  if (!snap.exists || !isActiveUserIdRegistryEntry(snap.data())) {
    throw new HttpsError('not-found', 'User ID was not found.');
  }
  return { uid: snap.data().uid, publicId: id };
}

exports.ownerSetPlatformRole = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await assertOwner(request.auth.uid);
  const role = String(request.data.role || '').trim();
  if (!ASSIGNABLE_ROLES.includes(role)) {
    throw new HttpsError('invalid-argument', 'Unsupported platform role.');
  }
  const target = await resolveUser(request.data.targetPublicId);
  if (target.uid === request.auth.uid) {
    throw new HttpsError('failed-precondition', 'Owner role cannot be changed here.');
  }
  const parentPublicId = String(request.data.parentPublicId || '').trim();
  let parentUid = '';
  const allowedParents = {
    'Super Admin': ['Manager'],
    'Admin': ['Super Admin'],
    'BD': ['Super Admin', 'Admin'],
    'Agency': ['Super Admin', 'Admin', 'BD'],
    'Host': ['Agency'],
    'Seller': ['Manager', 'Super Admin'],
  };
  if (role !== 'Manager' && role !== 'User') {
    if (!parentPublicId) throw new HttpsError('invalid-argument', 'A parent public User ID is required for this role.');
    const parent = await resolveUser(parentPublicId);
    parentUid = parent.uid;
    const parentRoleSnap = await db.collection('platformRoles').doc(parentUid).get();
    const parentRole = String(parentRoleSnap.data()?.role || 'User');
    if (!(allowedParents[role] || []).includes(parentRole)) {
      throw new HttpsError('failed-precondition', 'The selected parent role is not allowed for this role.');
    }
  }
  const roleRef = db.collection('platformRoles').doc(target.uid);
  const targetBanRef = db.collection('accountBans').doc(target.uid);
  const parentRoleRef = parentUid ? db.collection('platformRoles').doc(parentUid) : null;
  const parentBanRef = parentUid ? db.collection('accountBans').doc(parentUid) : null;
  const auditRef = db.collection('adminAuditLogs').doc();
  await db.runTransaction(async (tx) => {
    // Read role and ban state inside the transaction to prevent stale hierarchy
    // decisions while another Owner action changes a parent or target.
    const oldSnap = await tx.get(roleRef);
    const targetBanSnap = await tx.get(targetBanRef);
    const parentRoleSnap = parentRoleRef ? await tx.get(parentRoleRef) : null;
    const parentBanSnap = parentBanRef ? await tx.get(parentBanRef) : null;
    const oldRole = String(oldSnap.data()?.role || 'User');
    if (oldRole === 'Owner') throw new HttpsError('permission-denied', 'The Owner role is protected.');
    if (targetBanSnap.data()?.active === true) {
      throw new HttpsError('failed-precondition', 'Unban the target account before changing its role.');
    }
    if (parentUid) {
      if (parentBanSnap?.data()?.active === true) {
        throw new HttpsError('failed-precondition', 'A restricted account cannot be assigned as a parent.');
      }
      const currentParentRole = String(parentRoleSnap?.data()?.role || 'User');
      if (!(allowedParents[role] || []).includes(currentParentRole)) {
        throw new HttpsError('failed-precondition', 'The parent role changed or is not allowed for this assignment.');
      }
      if (parentUid === target.uid) throw new HttpsError('failed-precondition', 'An account cannot be its own parent.');
      // Walk the live parent chain within this transaction, so a concurrent
      // role reassignment cannot create a cycle between validation and commit.
      let ancestorUid = parentUid;
      const visited = new Set();
      for (let depth = 0; depth < 8 && ancestorUid; depth++) {
        if (ancestorUid === target.uid) {
          throw new HttpsError('failed-precondition', 'This assignment would create a role hierarchy cycle.');
        }
        if (visited.has(ancestorUid)) {
          throw new HttpsError('failed-precondition', 'The existing role hierarchy contains a cycle.');
        }
        visited.add(ancestorUid);
        const ancestorSnap = await tx.get(db.collection('platformRoles').doc(ancestorUid));
        ancestorUid = String(ancestorSnap.data()?.parentUid || '');
      }
      if (ancestorUid) {
        throw new HttpsError('failed-precondition', 'The existing role hierarchy exceeds the supported depth.');
      }
    }
    tx.set(roleRef, {
      role,
      parentUid: parentUid || null,
      assignedBy: request.auth.uid,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    tx.set(auditRef, {
      action: 'owner_changed_platform_role',
      actorUid: request.auth.uid,
      targetUid: target.uid,
      targetPublicId: target.publicId,
      oldRole,
      newRole: role,
      parentUid: parentUid || null,
      createdAt: FieldValue.serverTimestamp(),
    });
  });
  return { success: true, publicId: target.publicId, role };
});

exports.ownerBanUser = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await assertOwner(request.auth.uid);
  const target = await resolveUser(request.data.targetPublicId);
  if (target.uid === request.auth.uid) throw new HttpsError('failed-precondition', 'Owner cannot ban their own account.');
  const reason = String(request.data.reason || 'Policy violation').trim().slice(0, 240);
  const banRef = db.collection('accountBans').doc(target.uid);
  const targetRoleRef = db.collection('platformRoles').doc(target.uid);
  const auditRef = db.collection('adminAuditLogs').doc();
  await db.runTransaction(async (tx) => {
    const roleSnap = await tx.get(targetRoleRef);
    const role = String(roleSnap.data()?.role || 'User');
    if (role.toLowerCase() === 'owner') {
      throw new HttpsError('permission-denied', 'The Owner account is protected from bans.');
    }
    tx.set(banRef, {
      uid: target.uid,
      publicId: target.publicId,
      active: true,
      reason,
      bannedBy: request.auth.uid,
      bannedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    tx.set(auditRef, {
      action: 'owner_banned_user',
      actorUid: request.auth.uid,
      targetUid: target.uid,
      targetPublicId: target.publicId,
      targetRole: role,
      reason,
      createdAt: FieldValue.serverTimestamp(),
    });
  });
  return { success: true, publicId: target.publicId, banned: true };
});

exports.ownerUnbanUser = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await assertOwner(request.auth.uid);
  const target = await resolveUser(request.data.targetPublicId);
  const banRef = db.collection('accountBans').doc(target.uid);
  const auditRef = db.collection('adminAuditLogs').doc();
  await db.runTransaction(async (tx) => {
    const banSnap = await tx.get(banRef);
    if (!banSnap.exists || banSnap.data()?.active !== true) {
      throw new HttpsError('failed-precondition', 'This account is not currently banned.');
    }
    tx.update(banRef, {
      active: false,
      unbannedBy: request.auth.uid,
      unbannedAt: FieldValue.serverTimestamp(),
    });
    tx.set(auditRef, {
      action: 'owner_unbanned_user',
      actorUid: request.auth.uid,
      targetUid: target.uid,
      targetPublicId: target.publicId,
      createdAt: FieldValue.serverTimestamp(),
    });
  });
  return { success: true, publicId: target.publicId, banned: false };
});

exports.getMyAccountStatus = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const [banSnap, roleSnap] = await Promise.all([
    db.collection('accountBans').doc(request.auth.uid).get(),
    db.collection('platformRoles').doc(request.auth.uid).get(),
  ]);
  const ban = banSnap.data() || {};
  const role = String(roleSnap.data()?.role || 'User');
  return {
    banned: ban.active === true,
    reason: ban.active === true ? String(ban.reason || '') : '',
    role,
    hierarchy: {
      parentUid: String(roleSnap.data()?.parentUid || ''),
      canViewTeamFinancials: ['Manager', 'Super Admin', 'Admin', 'BD', 'Agency'].includes(role),
      visibleFields: role === 'BD' ? ['usdBalance', 'diamondBalance'] :
        ['Manager', 'Super Admin', 'Admin', 'Agency'].includes(role) ? ['usdBalance'] : [],
    },
  };
});

exports.getRoleScopedFinancialOverview = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  const ownRoleSnap = await db.collection('platformRoles').doc(uid).get();
  const ownRole = String(ownRoleSnap.data()?.role || 'User');
  const banSnap = await db.collection('accountBans').doc(uid).get();
  if (banSnap.data()?.active === true) throw new HttpsError('permission-denied', 'This account is restricted.');
  if (ownRole === 'Owner') {
    throw new HttpsError('failed-precondition', 'Owner-wide financial reporting requires the separate Owner treasury dashboard.');
  }
  const visibleRoles = {
    'Manager': ['Super Admin', 'Admin', 'BD', 'Agency', 'Host', 'Seller', 'User'],
    'Super Admin': ['Admin', 'BD', 'Agency', 'Host'],
    'Admin': ['BD', 'Agency', 'Host'],
    'BD': ['Agency', 'Host'],
    'Agency': ['Host'],
  };
  if (!visibleRoles[ownRole]) return { role: ownRole, accounts: [] };
  const descendants = new Map();
  let frontier = [uid];
  for (let depth = 0; depth < 5 && frontier.length; depth++) {
    const next = [];
    for (const parentUid of frontier) {
      const children = await db.collection('platformRoles').where('parentUid', '==', parentUid).limit(500).get();
      for (const doc of children.docs) {
        if (descendants.has(doc.id)) continue;
        descendants.set(doc.id, String(doc.data().role || 'User'));
        next.push(doc.id);
      }
    }
    frontier = next;
  }
  const accounts = [];
  for (const [targetUid, targetRole] of descendants.entries()) {
    if (!visibleRoles[ownRole].includes(targetRole)) continue;
    const [profileSnap, walletSnap, banSnap] = await Promise.all([
      db.collection('users').doc(targetUid).get(),
      db.collection('wallets').doc(targetUid).get(),
      db.collection('accountBans').doc(targetUid).get(),
    ]);
    // Restricted accounts are excluded from team financial summaries.
    if (banSnap.data()?.active === true) continue;
    const profile = profileSnap.data() || {};
    const wallet = walletSnap.data() || {};
    const row = {
      userId: String(profile.userId || ''),
      name: String(profile.name || 'Chippi Party User'),
      role: targetRole,
      usdBalance: Number(wallet.usdBalance || 0),
    };
    if (ownRole === 'BD') row.diamondBalance = Number(wallet.diamondBalance || 0);
    accounts.push(row);
  }
  return { role: ownRole, accounts };
});


// Owner-only, paginated financial oversight. This reads wallet documents
// without changing balances; all money movement remains in transaction callables.
exports.ownerGetFinancialOverview = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await assertOwner(request.auth.uid);
  const requestedLimit = Number(request.data?.limit || 50);
  const limit = Number.isInteger(requestedLimit) ? Math.min(Math.max(requestedLimit, 1), 100) : 50;
  const cursor = String(request.data?.cursor || '');
  let query = db.collection('wallets').orderBy(FieldPath.documentId()).limit(limit + 1);
  if (cursor) query = query.startAfter(cursor);
  const walletSnap = await query.get();
  const hasMore = walletSnap.docs.length > limit;
  const page = walletSnap.docs.slice(0, limit);
  const accounts = await Promise.all(page.map(async (walletDoc) => {
    const uid = walletDoc.id;
    const [profileSnap, roleSnap, banSnap] = await Promise.all([
      db.collection('users').doc(uid).get(),
      db.collection('platformRoles').doc(uid).get(),
      db.collection('accountBans').doc(uid).get(),
    ]);
    const wallet = walletDoc.data() || {};
    const profile = profileSnap.data() || {};
    const role = roleSnap.data() || {};
    return {
      uid,
      userId: String(profile.userId || ''),
      name: String(profile.name || 'Chippi Party User'),
      role: String(role.role || 'User'),
      parentUid: String(role.parentUid || ''),
      banned: banSnap.data()?.active === true,
      ccBalance: Number(wallet.ccBalance || 0),
      diamondBalance: Number(wallet.diamondBalance || 0),
      crystalBalance: Number(wallet.crystalBalance || 0),
      usdBalance: Number(wallet.usdBalance || 0),
    };
  }));
  const treasurySnap = await db.collection('ccTreasury').doc('main').get();
  const treasury = treasurySnap.data() || {};
  return {
    accounts,
    nextCursor: hasMore ? page[page.length - 1].id : null,
    hasMore,
    treasury: {
      balance: Number(treasury.balance || 0),
      totalMinted: Number(treasury.totalMinted || 0),
    },
    walletAccountsReturned: accounts.length,
  };
});


// Owner-only audit feed, paginated newest first.
exports.ownerGetAuditLogs = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await assertOwner(request.auth.uid);
  const requestedLimit = Number(request.data?.limit || 50);
  const limit = Number.isInteger(requestedLimit) ? Math.min(Math.max(requestedLimit, 1), 100) : 50;
  const cursor = String(request.data?.cursor || '');
  let query = db.collection('adminAuditLogs').orderBy('createdAt', 'desc').limit(limit + 1);
  if (cursor) {
    const cursorSnap = await db.collection('adminAuditLogs').doc(cursor).get();
    if (!cursorSnap.exists) throw new HttpsError('invalid-argument', 'Invalid audit cursor.');
    query = query.startAfter(cursorSnap);
  }
  const snap = await query.get();
  const hasMore = snap.docs.length > limit;
  const docs = snap.docs.slice(0, limit);
  return {
    entries: docs.map((doc) => {
      const data = doc.data() || {};
      return {
        id: doc.id,
        action: String(data.action || ''),
        actorUid: String(data.actorUid || ''),
        targetUid: String(data.targetUid || ''),
        targetPublicId: String(data.targetPublicId || ''),
        amount: Number(data.amount || 0),
        reason: String(data.reason || ''),
        createdAt: data.createdAt?.toDate?.().toISOString?.() || null,
      };
    }),
    nextCursor: hasMore ? docs[docs.length - 1].id : null,
    hasMore,
  };
});

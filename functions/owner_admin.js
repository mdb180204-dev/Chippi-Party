const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const db = getFirestore();
const ASSIGNABLE_ROLES = ['User', 'Manager', 'Super Admin', 'Admin', 'BD', 'Agency', 'Host'];

async function assertOwner(uid) {
  const snap = await db.collection('platformRoles').doc(uid).get();
  if (String(snap.data()?.role || '').toLowerCase() !== 'owner') {
    throw new HttpsError('permission-denied', 'Only the Owner can manage platform roles and account bans.');
  }
}

async function resolveUser(publicId) {
  const id = String(publicId || '').trim();
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(id)) {
    throw new HttpsError('invalid-argument', 'Enter a valid public User ID.');
  }
  const snap = await db.collection('userIds').doc(id).get();
  if (!snap.exists || typeof snap.data()?.uid !== 'string') {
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
  const roleRef = db.collection('platformRoles').doc(target.uid);
  const auditRef = db.collection('adminAuditLogs').doc();
  await db.runTransaction(async (tx) => {
    const oldSnap = await tx.get(roleRef);
    const oldRole = String(oldSnap.data()?.role || 'User');
    if (oldRole === 'Owner') throw new HttpsError('permission-denied', 'The Owner role is protected.');
    tx.set(roleRef, {
      role,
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
  const auditRef = db.collection('adminAuditLogs').doc();
  await db.runTransaction(async (tx) => {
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
  return {
    banned: ban.active === true,
    reason: ban.active === true ? String(ban.reason || '') : '',
    role: String(roleSnap.data()?.role || 'User'),
  };
});

const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { calculateGiftSettlement } = require('./gift-settlement');

initializeApp();
const db = getFirestore();
const { randomInt } = require('node:crypto');

// Atomically assign each signed-in account a unique public numeric User ID.
// Existing IDs are preserved; new accounts default to seven digits.
exports.ensureUserId = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  const banSnap = await db.collection('accountBans').doc(uid).get();
  if (banSnap.data()?.active === true) {
    throw new HttpsError('permission-denied', 'This account is restricted.');
  }

  const profileRef = db.collection('users').doc(uid);
  const userId = await db.runTransaction(async (tx) => {
    const profileSnap = await tx.get(profileRef);
    const profile = profileSnap.data() || {};
    const existingId = String(profile.userId || '').trim();

    if (existingId) {
      const existingRef = db.collection('userIds').doc(existingId);
      const existingRegistry = await tx.get(existingRef);
      if (existingRegistry.exists) {
        const entry = existingRegistry.data() || {};
        if (entry.retired === true || entry.uid !== uid) {
          throw new HttpsError('failed-precondition', 'The existing User ID needs Owner review.');
        }
      } else {
        tx.create(existingRef, { uid, createdAt: FieldValue.serverTimestamp(), restoredForExistingProfile: true });
      }
      return existingId;
    }

    const policySnap = await tx.get(db.collection('platformConfig').doc('identifierPolicy'));
    const digitsValue = policySnap.data()?.userIdDigits ?? 7;
    const digits = Number(digitsValue);
    if (!Number.isInteger(digits) || digits !== 7) {
      throw new HttpsError('failed-precondition', 'The default User ID setting must be seven digits.');
    }

    const candidates = [];
    const refs = [];
    for (let i = 0; i < 30; i++) {
      const candidate = String(randomInt(1000000, 10000000));
      if (candidates.includes(candidate)) continue;
      candidates.push(candidate);
      refs.push(db.collection('userIds').doc(candidate));
    }
    const snapshots = [];
    for (const ref of refs) snapshots.push(await tx.get(ref));
    const freeIndex = snapshots.findIndex((snap) => !snap.exists);
    if (freeIndex < 0) {
      throw new HttpsError('resource-exhausted', 'Could not allocate a User ID. Please try again.');
    }

    const allocatedId = candidates[freeIndex];
    tx.create(refs[freeIndex], { uid, createdAt: FieldValue.serverTimestamp() });
    tx.set(profileRef, {
      name: String(profile.name || request.auth.token.name || 'Chippi Party User'),
      country: String(profile.country || 'Bangladesh'),
      gender: String(profile.gender || 'Not selected'),
      userId: allocatedId,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    return allocatedId;
  });

  return { success: true, userId };
});

const allowedGiftPrices = new Set([100, 500, 1000, 5000, 10000, 50000, 100000, 500000, 1000000, 2000000]);

exports.sendGift = onCall({ region: 'asia-south1', enforceAppCheck: false }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const senderUid = request.auth.uid;
  const receiverPublicId = String(request.data.receiverPublicId || '').trim();
  const giftName = String(request.data.giftName || '').trim();
  const price = Number(request.data.price);
  const requestId = String(request.data.requestId || '').trim();
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(receiverPublicId) || !giftName || giftName.length > 40 || !allowedGiftPrices.has(price) || !/^[a-f0-9]{32}$/.test(requestId)) {
    throw new HttpsError('invalid-argument', 'Invalid receiver, gift details, or request ID.');
  }

  const txRef = db.collection('giftTransactions').doc();
  const sentLedgerRef = db.collection('walletTransactions').doc();
  const receivedLedgerRef = db.collection('walletTransactions').doc();
  const idRef = db.collection('userIds').doc(receiverPublicId);
  const idempotencyRef = db.collection('giftRequestKeys').doc(senderUid + '_' + requestId);

  const result = await db.runTransaction(async (tx) => {
    const previousRequest = await tx.get(idempotencyRef);
    if (previousRequest.exists) {
      const previous = previousRequest.data();
      if (previous.receiverPublicId !== receiverPublicId || previous.giftName !== giftName || previous.price !== price) {
        throw new HttpsError('already-exists', 'This request ID was already used for a different gift.');
      }
      return {
        success: true,
        giftTransactionId: previous.giftTransactionId,
        price: previous.price,
        cashback: previous.cashback,
        diamonds: previous.diamonds,
        duplicate: true
      };
    }

    const idSnap = await tx.get(idRef);
    if (!idSnap.exists || typeof idSnap.data().uid !== 'string') {
      throw new HttpsError('not-found', 'User ID was not found.');
    }
    const receiverUid = idSnap.data().uid;
    const senderRef = db.collection('wallets').doc(senderUid);
    const receiverRef = db.collection('wallets').doc(receiverUid);
    const senderSnap = await tx.get(senderRef);
    const receiverSnap = senderUid === receiverUid ? senderSnap : await tx.get(receiverRef);
    const sender = senderSnap.exists ? senderSnap.data() : {};
    const receiver = receiverSnap.exists ? receiverSnap.data() : {};
    const senderBalance = Number(sender.ccBalance || 0);
    if (!Number.isSafeInteger(senderBalance) || senderBalance < price) {
      throw new HttpsError('failed-precondition', 'Not enough CC balance.');
    }
    // Intentional repeat sends use a fresh requestId; transport retries reuse the same key.
    const receiverBalance = Number(receiver.ccBalance || 0);
    const receiverDiamonds = Number(receiver.diamondBalance || 0);
    const isSelfGift = senderUid === receiverUid;
    const settlement = calculateGiftSettlement({ senderBalance, receiverBalance, receiverDiamonds, price, isSelfGift });
    const { cashback, diamonds } = settlement;
    if (!Number.isSafeInteger(receiverBalance) || receiverBalance < 0 ||
        !Number.isSafeInteger(receiverDiamonds) || receiverDiamonds < 0 ||
        settlement.receiverDiamondsAfter > Number.MAX_SAFE_INTEGER ||
        settlement.receiverBalanceAfter > Number.MAX_SAFE_INTEGER) {
      throw new HttpsError('failed-precondition', 'Wallet balance is invalid or exceeds the supported limit.');
    }

    if (isSelfGift) {
      tx.set(senderRef, {
        ccBalance: settlement.senderBalanceAfter,
        diamondBalance: settlement.receiverDiamondsAfter,
        updatedAt: FieldValue.serverTimestamp()
      }, { merge: true });
    } else {
      tx.set(senderRef, { ccBalance: settlement.senderBalanceAfter, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
      tx.set(receiverRef, {
        ccBalance: settlement.receiverBalanceAfter,
        diamondBalance: settlement.receiverDiamondsAfter,
        updatedAt: FieldValue.serverTimestamp()
      }, { merge: true });
    }
    const createdAt = FieldValue.serverTimestamp();
    tx.create(txRef, { senderUid, receiverUid, receiverPublicId, giftName, price, cashback, diamonds, createdAt });
    tx.create(sentLedgerRef, {
      type: 'gift_sent', uid: senderUid, counterpartyUid: receiverUid,
      amountCC: -price, referenceId: txRef.id, createdAt
    });
    tx.create(receivedLedgerRef, {
      type: isSelfGift ? 'gift_self_received' : 'gift_received',
      uid: receiverUid, counterpartyUid: senderUid,
      amountCC: cashback, amountDiamonds: diamonds,
      referenceId: txRef.id, createdAt
    });
    tx.create(idempotencyRef, {
      senderUid, receiverUid, receiverPublicId, giftName, price, cashback, diamonds,
      giftTransactionId: txRef.id, createdAt
    });
    return { success: true, giftTransactionId: txRef.id, price, cashback, diamonds, duplicate: false };
  });

  return result;
});

exports.followUser = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const followerUid = request.auth.uid;
  const targetPublicId = String(request.data.targetPublicId || '').trim();
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(targetPublicId)) throw new HttpsError('invalid-argument', 'Invalid User ID.');
  const targetSnap = await db.collection('userIds').doc(targetPublicId).get();
  if (!targetSnap.exists) throw new HttpsError('not-found', 'User ID was not found.');
  const targetUid = targetSnap.data().uid;
  if (targetUid === followerUid) throw new HttpsError('failed-precondition', 'You cannot follow yourself.');
  const [targetProfileSnap, followerProfileSnap] = await Promise.all([
    db.collection('users').doc(targetUid).get(),
    db.collection('users').doc(followerUid).get()
  ]);
  const targetProfile = targetProfileSnap.data() || {};
  const followerProfile = followerProfileSnap.data() || {};
  const followingRef = db.collection('follows').doc(followerUid).collection('following').doc(targetUid);
  const followerRef = db.collection('follows').doc(targetUid).collection('followers').doc(followerUid);
  await db.runTransaction(async (tx) => {
    const existing = await tx.get(followingRef);
    if (existing.exists) return;
    tx.set(followingRef, { uid: targetUid, publicId: targetPublicId, name: String(targetProfile.name || 'Chippi Party User'), createdAt: FieldValue.serverTimestamp() });
    tx.set(followerRef, { uid: followerUid, publicId: String(followerProfile.userId || ''), name: String(followerProfile.name || 'Chippi Party User'), createdAt: FieldValue.serverTimestamp() });
    tx.set(db.collection('users').doc(followerUid), { followingCount: FieldValue.increment(1) }, { merge: true });
    tx.set(db.collection('users').doc(targetUid), { followerCount: FieldValue.increment(1) }, { merge: true });
  });
  return { success: true, following: true };
});

exports.unfollowUser = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const followerUid = request.auth.uid;
  const targetPublicId = String(request.data.targetPublicId || '').trim();
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(targetPublicId)) throw new HttpsError('invalid-argument', 'Invalid User ID.');
  const targetSnap = await db.collection('userIds').doc(targetPublicId).get();
  if (!targetSnap.exists) throw new HttpsError('not-found', 'User ID was not found.');
  const targetUid = targetSnap.data().uid;
  const followingRef = db.collection('follows').doc(followerUid).collection('following').doc(targetUid);
  const followerRef = db.collection('follows').doc(targetUid).collection('followers').doc(followerUid);
  await db.runTransaction(async (tx) => {
    const existing = await tx.get(followingRef);
    if (!existing.exists) return;
    tx.delete(followingRef);
    tx.delete(followerRef);
    tx.set(db.collection('users').doc(followerUid), { followingCount: FieldValue.increment(-1) }, { merge: true });
    tx.set(db.collection('users').doc(targetUid), { followerCount: FieldValue.increment(-1) }, { merge: true });
  });
  return { success: true, following: false };
});

exports.recordProfileVisit = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const visitorUid = request.auth.uid;
  const targetPublicId = String(request.data.targetPublicId || '').trim();
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(targetPublicId)) throw new HttpsError('invalid-argument', 'Invalid User ID.');
  const targetSnap = await db.collection('userIds').doc(targetPublicId).get();
  if (!targetSnap.exists) throw new HttpsError('not-found', 'User ID was not found.');
  const targetUid = targetSnap.data().uid;
  if (targetUid === visitorUid) return { success: true, selfVisit: true };
  const visitorProfile = await db.collection('users').doc(visitorUid).get();
  const targetProfile = await db.collection('users').doc(targetUid).get();
  const visitRef = db.collection('profileVisitors').doc(targetUid).collection('visits').doc(visitorUid);
  const targetRef = db.collection('users').doc(targetUid);
  await db.runTransaction(async (tx) => {
    const previous = await tx.get(visitRef);
    if (!previous.exists) {
      tx.set(visitRef, {
        visitorUid,
        visitorName: String(visitorProfile.data()?.name || 'Chippi Party User'),
        visitorUserId: String(visitorProfile.data()?.userId || ''),
        visitorImageBase64: String(visitorProfile.data()?.imageBase64 || ''),
        visitedAt: FieldValue.serverTimestamp(),
      });
      tx.set(targetRef, { profileVisitCount: FieldValue.increment(1) }, { merge: true });
    } else {
      tx.update(visitRef, { visitedAt: FieldValue.serverTimestamp() });
    }
  });
  return { success: true, visitedUser: String(targetProfile.data()?.name || 'User') };
});


exports.registerReferral = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const newUid = request.auth.uid;
  const referrerPublicId = String(request.data.referrerPublicId || '').trim();
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(referrerPublicId)) throw new HttpsError('invalid-argument', 'Invalid referral ID.');
  const referrerSnap = await db.collection('userIds').doc(referrerPublicId).get();
  if (!referrerSnap.exists) throw new HttpsError('not-found', 'Referral user was not found.');
  const referrerUid = referrerSnap.data().uid;
  if (referrerUid === newUid) throw new HttpsError('failed-precondition', 'You cannot use your own referral ID.');
  const referralRef = db.collection('referrals').doc(newUid);
  await db.runTransaction(async (tx) => {
    const existing = await tx.get(referralRef);
    if (existing.exists) throw new HttpsError('already-exists', 'A referral has already been attached to this account.');
    tx.set(referralRef, {
      invitedUid: newUid,
      referrerUid,
      referrerPublicId,
      status: 'pending_review',
      createdAt: FieldValue.serverTimestamp()
    });
    tx.set(db.collection('adminAuditLogs').doc(), {
      action: 'referral_registered',
      actorUid: newUid,
      targetUid: referrerUid,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, status: 'pending_review' };
});


exports.submitSupportTicket = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const category = String(request.data.category || '').trim();
  const message = String(request.data.message || '').trim();
  if (!['Account', 'Audio Room', 'Gift or Wallet', 'Safety', 'Feedback', 'Other'].includes(category) ||
      message.length < 10 || message.length > 2000) {
    throw new HttpsError('invalid-argument', 'Choose a category and enter 10 to 2000 characters.');
  }
  const ref = await db.collection('supportTickets').add({
    userUid: request.auth.uid,
    category,
    message,
    status: 'open',
    createdAt: FieldValue.serverTimestamp()
  });
  return { success: true, ticketId: ref.id };
});


exports.requestDiamondExchange = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  const roleSnap = await db.collection('platformRoles').doc(uid).get();
  const role = String(roleSnap.data()?.role || '');
  if (role !== 'Host') throw new HttpsError('permission-denied', 'Only approved Hosts can request Diamond Exchange.');
  const walletRef = db.collection('wallets').doc(uid);
  const requestRef = db.collection('diamondExchangeRequests').doc();
  await db.runTransaction(async (tx) => {
    const walletSnap = await tx.get(walletRef);
    const wallet = walletSnap.data() || {};
    const diamonds = Number(wallet.diamondBalance || 0);
    if (!Number.isSafeInteger(diamonds) || diamonds < 100000) {
      throw new HttpsError('failed-precondition', 'At least 100,000 Diamonds are required.');
    }
    const pending = await tx.get(db.collection('diamondExchangeRequests')
      .where('uid', '==', uid).where('status', '==', 'pending').limit(1));
    if (!pending.empty) throw new HttpsError('already-exists', 'You already have a pending exchange request.');
    tx.create(requestRef, {
      uid,
      diamondsRequested: diamonds,
      status: 'pending',
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, requestId: requestRef.id, status: 'pending' };
});

// Agency Owner invites a user by public ID. The invited user must accept
// before their platform role is changed to Host.
exports.createAgencyInvitation = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const agencyUid = request.auth.uid;
  const targetPublicId = String(request.data.targetPublicId || '').trim();
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(targetPublicId)) {
    throw new HttpsError('invalid-argument', 'Enter a valid User ID.');
  }

  const agencyRoleRef = db.collection('platformRoles').doc(agencyUid);
  const agencyRoleSnap = await agencyRoleRef.get();
  const agencyRole = agencyRoleSnap.data() || {};
  if (agencyRole.role !== 'Agency') {
    throw new HttpsError('permission-denied', 'Only an Agency Owner can invite Hosts.');
  }

  const targetIdSnap = await db.collection('userIds').doc(targetPublicId).get();
  if (!targetIdSnap.exists || typeof targetIdSnap.data().uid !== 'string') {
    throw new HttpsError('not-found', 'User ID was not found.');
  }
  const targetUid = targetIdSnap.data().uid;
  if (targetUid === agencyUid) {
    throw new HttpsError('failed-precondition', 'You cannot invite your own account.');
  }

  const targetRoleRef = db.collection('platformRoles').doc(targetUid);
  const invitationRef = db.collection('agencyInvitations').doc(agencyUid + '_' + targetUid);
  const auditRef = db.collection('adminAuditLogs').doc();

  await db.runTransaction(async (tx) => {
    const targetRoleSnap = await tx.get(targetRoleRef);
    const existingInvitationSnap = await tx.get(invitationRef);
    const targetRole = targetRoleSnap.data() || {};
    if (targetRole.role && targetRole.role !== 'User') {
      throw new HttpsError('failed-precondition', 'This account already has a platform role.');
    }
    if (existingInvitationSnap.exists && existingInvitationSnap.data().status === 'pending') {
      throw new HttpsError('already-exists', 'An invitation is already pending for this user.');
    }
    tx.set(invitationRef, {
      agencyUid,
      agencyName: String(agencyRole.agencyName || agencyRole.name || 'Chippi Party Agency'),
      targetUid,
      targetPublicId,
      status: 'pending',
      createdAt: FieldValue.serverTimestamp()
    });
    tx.create(auditRef, {
      action: 'AGENCY_HOST_INVITED',
      actorUid: agencyUid,
      targetUid,
      targetPublicId,
      createdAt: FieldValue.serverTimestamp()
    });
  });

  return { success: true, invitationId: invitationRef.id, status: 'pending' };
});

// Only the invited account can accept or decline its own invitation.
exports.respondAgencyInvitation = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const targetUid = request.auth.uid;
  const invitationId = String(request.data.invitationId || '').trim();
  const decision = String(request.data.decision || '').trim();
  if (!/^[A-Za-z0-9_-]{1,128}$/.test(invitationId) || !['accept', 'decline'].includes(decision)) {
    throw new HttpsError('invalid-argument', 'Invalid invitation response.');
  }

  const invitationRef = db.collection('agencyInvitations').doc(invitationId);
  const targetRoleRef = db.collection('platformRoles').doc(targetUid);
  const auditRef = db.collection('adminAuditLogs').doc();

  await db.runTransaction(async (tx) => {
    const invitationSnap = await tx.get(invitationRef);
    if (!invitationSnap.exists) throw new HttpsError('not-found', 'Invitation was not found.');
    const invitation = invitationSnap.data();
    const targetRoleSnap = await tx.get(targetRoleRef);
    const agencyRoleRef = db.collection('platformRoles').doc(invitation.agencyUid);
    const agencyRoleSnap = await tx.get(agencyRoleRef);
    if (invitation.targetUid !== targetUid) {
      throw new HttpsError('permission-denied', 'This invitation belongs to another user.');
    }
    if (invitation.status !== 'pending') {
      throw new HttpsError('failed-precondition', 'This invitation is no longer pending.');
    }

    if (decision === 'decline') {
      tx.update(invitationRef, {
        status: 'declined',
        respondedAt: FieldValue.serverTimestamp()
      });
      tx.create(auditRef, {
        action: 'AGENCY_HOST_INVITATION_DECLINED',
        actorUid: targetUid,
        agencyUid: invitation.agencyUid,
        createdAt: FieldValue.serverTimestamp()
      });
      return;
    }

    if (agencyRoleSnap.data()?.role !== 'Agency') {
      throw new HttpsError('failed-precondition', 'This Agency is no longer active.');
    }

    const existingRole = targetRoleSnap.data() || {};
    if (existingRole.role && existingRole.role !== 'User') {
      throw new HttpsError('failed-precondition', 'Your account already has a platform role.');
    }

    const agencyHostRef = db.collection('agencyHosts')
      .doc(invitation.agencyUid).collection('hosts').doc(targetUid);
    tx.set(targetRoleRef, {
      uid: targetUid,
      role: 'Host',
      agencyUid: invitation.agencyUid,
      assignedBy: invitation.agencyUid,
      assignedAt: FieldValue.serverTimestamp()
    }, { merge: true });
    tx.set(agencyHostRef, {
      uid: targetUid,
      publicId: invitation.targetPublicId,
      agencyUid: invitation.agencyUid,
      joinedAt: FieldValue.serverTimestamp(),
      status: 'active'
    });
    tx.update(invitationRef, {
      status: 'accepted',
      respondedAt: FieldValue.serverTimestamp()
    });
    tx.create(auditRef, {
      action: 'AGENCY_HOST_INVITATION_ACCEPTED',
      actorUid: targetUid,
      agencyUid: invitation.agencyUid,
      createdAt: FieldValue.serverTimestamp()
    });
  });

  return { success: true, status: decision === 'accept' ? 'accepted' : 'declined' };
});

// Agency dashboard data is returned only to the Agency Owner who owns it.
exports.getAgencyDashboard = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const agencyUid = request.auth.uid;
  const roleSnap = await db.collection('platformRoles').doc(agencyUid).get();
  if (roleSnap.data()?.role !== 'Agency') {
    throw new HttpsError('permission-denied', 'Agency Owner permission required.');
  }

  const [hostsSnap, invitationsSnap] = await Promise.all([
    db.collection('agencyHosts').doc(agencyUid).collection('hosts')
      .where('status', '==', 'active').limit(200).get(),
    db.collection('agencyInvitations').where('agencyUid', '==', agencyUid)
      .limit(200).get()
  ]);

  return {
    hosts: hostsSnap.docs.map(doc => ({
      uid: doc.id,
      publicId: String(doc.data().publicId || ''),
      joinedAt: doc.data().joinedAt?.toMillis?.() || null
    })),
    pendingInvitations: invitationsSnap.docs.filter(doc => doc.data().status === 'pending').map(doc => ({
      invitationId: doc.id,
      targetPublicId: String(doc.data().targetPublicId || ''),
      createdAt: doc.data().createdAt?.toMillis?.() || null
    }))
  };
});

// A user can retrieve only invitations addressed to their own Firebase UID.
exports.getMyAgencyInvitations = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const snap = await db.collection('agencyInvitations')
    .where('targetUid', '==', request.auth.uid)
    .limit(100).get();
  return {
    invitations: snap.docs.filter(doc => doc.data().status === 'pending').map(doc => ({
      invitationId: doc.id,
      agencyUid: String(doc.data().agencyUid || ''),
      agencyName: String(doc.data().agencyName || 'Chippi Party Agency'),
      createdAt: doc.data().createdAt?.toMillis?.() || null
    }))
  };
});


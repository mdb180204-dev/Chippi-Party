const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

initializeApp();
const db = getFirestore();
const allowedGiftPrices = new Set([100, 500, 1000, 5000, 10000, 50000, 100000, 500000, 1000000, 2000000]);

exports.sendGift = onCall({ region: 'asia-south1', enforceAppCheck: false }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const senderUid = request.auth.uid;
  const receiverPublicId = String(request.data.receiverPublicId || '').trim();
  const giftName = String(request.data.giftName || '').trim();
  const price = Number(request.data.price);
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(receiverPublicId) || !giftName || giftName.length > 40 || !allowedGiftPrices.has(price)) {
    throw new HttpsError('invalid-argument', 'Invalid receiver or gift details.');
  }

  const idRef = db.collection('userIds').doc(receiverPublicId);
  const idSnap = await idRef.get();
  if (!idSnap.exists || typeof idSnap.data().uid !== 'string') {
    throw new HttpsError('not-found', 'User ID was not found.');
  }
  const receiverUid = idSnap.data().uid;
  const senderRef = db.collection('wallets').doc(senderUid);
  const receiverRef = db.collection('wallets').doc(receiverUid);
  const txRef = db.collection('giftTransactions').doc();

  await db.runTransaction(async (tx) => {
    const senderSnap = await tx.get(senderRef);
    const receiverSnap = senderUid === receiverUid ? senderSnap : await tx.get(receiverRef);
    const sender = senderSnap.exists ? senderSnap.data() : {};
    const receiver = receiverSnap.exists ? receiverSnap.data() : {};
    const senderBalance = Number(sender.ccBalance || 0);
    if (!Number.isSafeInteger(senderBalance) || senderBalance < price) {
      throw new HttpsError('failed-precondition', 'Not enough CC balance.');
    }
    const cashback = Math.floor(price * 0.20);
    const diamonds = price;

    if (senderUid === receiverUid) {
      tx.set(senderRef, {
        ccBalance: senderBalance - price + cashback,
        diamondBalance: Number(sender.diamondBalance || 0) + diamonds,
        updatedAt: FieldValue.serverTimestamp()
      }, { merge: true });
    } else {
      tx.set(senderRef, {
        ccBalance: senderBalance - price,
        updatedAt: FieldValue.serverTimestamp()
      }, { merge: true });
      tx.set(receiverRef, {
        ccBalance: Number(receiver.ccBalance || 0) + cashback,
        diamondBalance: Number(receiver.diamondBalance || 0) + diamonds,
        updatedAt: FieldValue.serverTimestamp()
      }, { merge: true });
    }
    const createdAt = FieldValue.serverTimestamp();
    const ledgerRef = db.collection('walletTransactions').doc();
    tx.set(txRef, {
      senderUid, receiverUid, receiverPublicId, giftName, price,
      cashback, diamonds, hostShare: Math.floor(price * 0.60),
      appShare: price - Math.floor(price * 0.60),
      createdAt
    });
    tx.set(ledgerRef, {
      type: 'gift_sent', uid: senderUid, counterpartyUid: receiverUid,
      amountCC: -price, referenceId: txRef.id, createdAt
    });
    if (senderUid !== receiverUid) {
      tx.set(db.collection('walletTransactions').doc(), {
        type: 'gift_received', uid: receiverUid, counterpartyUid: senderUid,
        amountCC: cashback, amountDiamonds: diamonds,
        referenceId: txRef.id, createdAt
      });
    } else {
      tx.set(db.collection('walletTransactions').doc(), {
        type: 'gift_self_received', uid: senderUid, counterpartyUid: senderUid,
        amountCC: cashback, amountDiamonds: diamonds,
        referenceId: txRef.id, createdAt
      });
    }
  });

  return { success: true, giftTransactionId: txRef.id, price, cashback: Math.floor(price * 0.20), diamonds: price };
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
      grossUsdEstimate: Number((diamonds / 100000 * 0.81).toFixed(2)),
      hostUsdEstimate: Number((diamonds / 100000 * 0.71).toFixed(2)),
      agencyUsdEstimate: Number((diamonds / 100000 * 0.10).toFixed(2)),
      status: 'pending',
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, requestId: requestRef.id, status: 'pending' };
});

// Owner-only identifier administration. User IDs and Room IDs live in separate
// registries, so the same public string may safely exist in both namespaces.
async function requireOwner(uid) {
  const roleSnap = await db.collection('platformRoles').doc(uid).get();
  if (String(roleSnap.data()?.role || '').toLowerCase() !== 'owner') {
    throw new HttpsError('permission-denied', 'Only the Owner can change public identifiers.');
  }
}

function validatePublicIdentifier(value, label) {
  const id = String(value || '').trim();
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(id)) {
    throw new HttpsError('invalid-argument', label + ' must be 1–32 letters, numbers, underscores, or hyphens.');
  }
  return id;
}

exports.ownerSetUserId = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await requireOwner(request.auth.uid);
  const targetUid = String(request.data.targetUid || '').trim();
  const newId = validatePublicIdentifier(request.data.userId, 'User ID');
  if (!targetUid) throw new HttpsError('invalid-argument', 'Target user is required.');

  const profileRef = db.collection('users').doc(targetUid);
  const newRegistryRef = db.collection('userIds').doc(newId);
  const auditRef = db.collection('adminAuditLogs').doc();
  await db.runTransaction(async (tx) => {
    const [profileSnap, newRegistrySnap] = await Promise.all([
      tx.get(profileRef), tx.get(newRegistryRef)
    ]);
    if (!profileSnap.exists) throw new HttpsError('not-found', 'User profile was not found.');
    if (newRegistrySnap.exists && newRegistrySnap.data()?.uid !== targetUid) {
      throw new HttpsError('already-exists', 'This User ID is already assigned.');
    }
    const oldId = String(profileSnap.data()?.userId || '');
    const oldRegistryRef = oldId ? db.collection('userIds').doc(oldId) : null;
    const oldRegistrySnap = oldRegistryRef ? await tx.get(oldRegistryRef) : null;
    tx.set(newRegistryRef, { uid: targetUid, assignedBy: request.auth.uid, updatedAt: FieldValue.serverTimestamp() });
    if (oldRegistryRef && oldId !== newId && oldRegistrySnap?.data()?.uid === targetUid) tx.delete(oldRegistryRef);
    tx.set(profileRef, { userId: newId, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    tx.set(auditRef, {
      action: 'owner_changed_user_id', actorUid: request.auth.uid,
      targetUid, oldId, newId, createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, userId: newId };
});

exports.ownerSetRoomId = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await requireOwner(request.auth.uid);
  const roomDocId = String(request.data.roomDocId || '').trim();
  const newId = validatePublicIdentifier(request.data.roomId, 'Room ID');
  if (!roomDocId) throw new HttpsError('invalid-argument', 'Target room is required.');

  const roomRef = db.collection('audioRooms').doc(roomDocId);
  const newRegistryRef = db.collection('roomIds').doc(newId);
  const auditRef = db.collection('adminAuditLogs').doc();
  await db.runTransaction(async (tx) => {
    const [roomSnap, newRegistrySnap] = await Promise.all([
      tx.get(roomRef), tx.get(newRegistryRef)
    ]);
    if (!roomSnap.exists) throw new HttpsError('not-found', 'Audio room was not found.');
    if (newRegistrySnap.exists && newRegistrySnap.data()?.roomDocId !== roomDocId) {
      throw new HttpsError('already-exists', 'This Room ID is already assigned.');
    }
    const oldId = String(roomSnap.data()?.publicRoomId || '');
    const oldRegistryRef = oldId ? db.collection('roomIds').doc(oldId) : null;
    const oldRegistrySnap = oldRegistryRef ? await tx.get(oldRegistryRef) : null;
    tx.set(newRegistryRef, {
      roomDocId, hostUid: roomSnap.data()?.hostUid || '',
      assignedBy: request.auth.uid, updatedAt: FieldValue.serverTimestamp()
    });
    if (oldRegistryRef && oldId !== newId && oldRegistrySnap?.data()?.roomDocId === roomDocId) tx.delete(oldRegistryRef);
    tx.update(roomRef, { publicRoomId: newId, updatedAt: FieldValue.serverTimestamp() });
    tx.set(auditRef, {
      action: 'owner_changed_room_id', actorUid: request.auth.uid,
      roomDocId, oldId, newId, createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, roomId: newId };
});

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
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(receiverPublicId) || !giftName || giftName.length > 40 ||
      !Number.isSafeInteger(price) || !allowedGiftPrices.has(price)) {
    throw new HttpsError('invalid-argument', 'Invalid receiver or gift details.');
  }

  const idSnap = await db.collection('userIds').doc(receiverPublicId).get();
  if (!idSnap.exists || typeof idSnap.data().uid !== 'string') {
    throw new HttpsError('not-found', 'User ID was not found.');
  }
  const receiverUid = idSnap.data().uid;
  const senderRef = db.collection('wallets').doc(senderUid);
  const receiverRef = db.collection('wallets').doc(receiverUid);
  const giftRef = db.collection('giftTransactions').doc();

  await db.runTransaction(async (tx) => {
    const senderSnap = await tx.get(senderRef);
    const receiverSnap = senderUid === receiverUid ? senderSnap : await tx.get(receiverRef);
    const sender = senderSnap.exists ? senderSnap.data() : {};
    const receiver = receiverSnap.exists ? receiverSnap.data() : {};
    const senderBalance = Number(sender.ccBalance || 0);
    const receiverDiamonds = Number(receiver.diamondBalance || 0);
    const receiverCrystals = Number(receiver.crystalBalance || 0);
    if (!Number.isSafeInteger(senderBalance) || senderBalance < price) {
      throw new HttpsError('failed-precondition', 'Not enough CC balance.');
    }
    if (!Number.isSafeInteger(receiverDiamonds) || !Number.isSafeInteger(receiverCrystals) ||
        receiverDiamonds + price > Number.MAX_SAFE_INTEGER ||
        receiverCrystals + Math.floor(price * 0.20) > Number.MAX_SAFE_INTEGER) {
      throw new HttpsError('failed-precondition', 'Wallet balance limit reached. Contact support.');
    }

    const crystalBonus = Math.floor(price * 0.20);
    const diamonds = price;
    const createdAt = FieldValue.serverTimestamp();

    if (senderUid === receiverUid) {
      tx.set(senderRef, {
        ccBalance: senderBalance - price,
        diamondBalance: receiverDiamonds + diamonds,
        crystalBalance: receiverCrystals + crystalBonus,
        updatedAt: FieldValue.serverTimestamp()
      }, { merge: true });
    } else {
      tx.set(senderRef, {
        ccBalance: senderBalance - price,
        updatedAt: FieldValue.serverTimestamp()
      }, { merge: true });
      tx.set(receiverRef, {
        diamondBalance: receiverDiamonds + diamonds,
        crystalBalance: receiverCrystals + crystalBonus,
        updatedAt: FieldValue.serverTimestamp()
      }, { merge: true });
    }

    tx.set(giftRef, {
      senderUid, receiverUid, receiverPublicId, giftName, price,
      crystalBonus, diamonds, createdAt
    });
    tx.set(db.collection('walletTransactions').doc(), {
      type: 'gift_sent', uid: senderUid, counterpartyUid: receiverUid,
      amountCC: -price, referenceId: giftRef.id, createdAt
    });
    tx.set(db.collection('walletTransactions').doc(), {
      type: senderUid === receiverUid ? 'gift_self_received' : 'gift_received',
      uid: receiverUid, counterpartyUid: senderUid,
      amountDiamonds: diamonds, amountCrystals: crystalBonus,
      referenceId: giftRef.id, createdAt
    });
  });

  return {
    success: true,
    giftTransactionId: giftRef.id,
    price,
    crystalBonus: Math.floor(price * 0.20),
    diamonds: price
  };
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


exports.convertCrystalsToCC = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  const amount = Number(request.data.amount);
  if (!Number.isSafeInteger(amount) || amount <= 0) {
    throw new HttpsError('invalid-argument', 'Enter a valid positive whole-number Crystal amount.');
  }
  const walletRef = db.collection('wallets').doc(uid);
  const ledgerRef = db.collection('walletTransactions').doc();
  await db.runTransaction(async (tx) => {
    const walletSnap = await tx.get(walletRef);
    if (!walletSnap.exists) throw new HttpsError('failed-precondition', 'Wallet not found.');
    const wallet = walletSnap.data() || {};
    const crystals = Number(wallet.crystalBalance || 0);
    const cc = Number(wallet.ccBalance || 0);
    if (!Number.isSafeInteger(crystals) || !Number.isSafeInteger(cc) ||
        crystals < amount || cc + amount > Number.MAX_SAFE_INTEGER) {
      throw new HttpsError('failed-precondition', 'Insufficient Crystal balance or wallet limit reached.');
    }
    const createdAt = FieldValue.serverTimestamp();
    tx.update(walletRef, {
      crystalBalance: crystals - amount,
      ccBalance: cc + amount,
      updatedAt: FieldValue.serverTimestamp()
    });
    tx.set(ledgerRef, {
      type: 'crystal_converted_to_cc',
      uid,
      amountCC: amount,
      amountCrystals: -amount,
      createdAt
    });
  });
  return { success: true, convertedCrystals: amount, receivedCC: amount };
});
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

initializeApp();
const db = getFirestore();
const allowedGiftPrices = new Set([100, 500, 1000, 5000, 10000, 50000, 100000, 500000, 1000000, 2000000]);

// Room Support always uses Saudi Arabia time, never the caller's device timezone.
const ROOM_SUPPORT_TIME_ZONE = 'Asia/Riyadh';
const riyadhDateFormatter = new Intl.DateTimeFormat('en-CA', {
  timeZone: ROOM_SUPPORT_TIME_ZONE,
  year: 'numeric',
  month: '2-digit',
  day: '2-digit',
});
function riyadhDateKey(date = new Date()) {
  return riyadhDateFormatter.format(date);
}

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



// Daily Sign-in rewards are non-currency inventory items only.
// Owner-managed config: appConfig/dailySignIn.rewards = seven objects:
// {id, type: frame|entry|gift|special, name, description?, assetId?, durationDays?}
exports.claimDailySignIn = onCall({ region: 'asia-south1', enforceAppCheck: false }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  const configRef = db.collection('appConfig').doc('dailySignIn');
  const stateRef = db.collection('users').doc(uid).collection('dailySignIn').doc('state');
  const now = new Date();
  const today = riyadhDateKey(now);
  const yesterday = riyadhDateKey(new Date(now.getTime() - 24 * 60 * 60 * 1000));
  let claimedReward;
  let claimedDay;
  await db.runTransaction(async (tx) => {
    const configSnap = await tx.get(configRef);
    const stateSnap = await tx.get(stateRef);
    if (!configSnap.exists) throw new HttpsError('failed-precondition', 'Daily rewards are not configured yet.');
    const rewards = configSnap.data().rewards;
    if (!Array.isArray(rewards) || rewards.length !== 7) {
      throw new HttpsError('failed-precondition', 'The Owner must configure all seven daily rewards.');
    }
    for (const reward of rewards) {
      if (!reward || typeof reward.id !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(reward.id) ||
          !['frame', 'entry', 'gift', 'special'].includes(reward.type) ||
          typeof reward.name !== 'string' || !reward.name.trim() || reward.name.length > 60) {
        throw new HttpsError('failed-precondition', 'Daily rewards contain an invalid item.');
      }
    }
    const previous = stateSnap.exists ? stateSnap.data() : {};
    if (previous.lastClaimDate === today) {
      throw new HttpsError('already-exists', 'You have already claimed today’s reward.');
    }
    const streak = previous.lastClaimDate === yesterday ? Number(previous.streak || 0) : 0;
    claimedDay = (streak % 7) + 1;
    claimedReward = rewards[claimedDay - 1];
    const itemRef = db.collection('userInventory').doc(uid).collection('items')
      .doc('daily_' + today + '_' + claimedReward.id);
    const itemSnap = await tx.get(itemRef);
    if (itemSnap.exists) throw new HttpsError('already-exists', 'This daily reward has already been granted.');
    const priorDays = previous.lastClaimDate === yesterday && Array.isArray(previous.claimedDays) ? previous.claimedDays.filter((v) => Number.isInteger(v) && v >= 1 && v <= 7) : [];
    const claimedDays = [...new Set([...priorDays, claimedDay])];
    tx.set(itemRef, {
      itemId: claimedReward.id,
      type: claimedReward.type,
      name: claimedReward.name.trim(),
      description: String(claimedReward.description || 'Daily Sign-in reward').slice(0, 240),
      assetId: typeof claimedReward.assetId === 'string' ? claimedReward.assetId : null,
      durationDays: Number.isInteger(claimedReward.durationDays) && claimedReward.durationDays > 0 ? claimedReward.durationDays : null,
      quantity: 1,
      source: 'daily_sign_in',
      claimedDay,
      claimDate: today,
      acquiredAt: FieldValue.serverTimestamp()
    });
    tx.set(stateRef, {
      claimedDays,
      streak: streak + 1,
      lastClaimDate: today,
      updatedAt: FieldValue.serverTimestamp()
    }, { merge: true });
    tx.set(db.collection('adminAuditLogs').doc(), {
      action: 'daily_sign_in_reward_granted',
      actorUid: uid,
      targetUid: uid,
      rewardId: claimedReward.id,
      rewardType: claimedReward.type,
      day: claimedDay,
      date: today,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, day: claimedDay, rewardId: claimedReward.id, rewardType: claimedReward.type, rewardName: claimedReward.name };
});


exports.getDailySignInAdminStatus = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const snap = await db.collection('platformRoles').doc(request.auth.uid).get();
  return { isOwner: snap.exists && snap.data().role === 'Owner' };
});

exports.updateDailySignInRewards = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  const roleSnap = await db.collection('platformRoles').doc(uid).get();
  if (!roleSnap.exists || roleSnap.data().role !== 'Owner') {
    throw new HttpsError('permission-denied', 'Only the Owner can configure Daily Sign-in rewards.');
  }
  const rewards = request.data.rewards;
  if (!Array.isArray(rewards) || rewards.length !== 7) {
    throw new HttpsError('invalid-argument', 'Exactly seven daily rewards are required.');
  }
  const allowed = new Set(['frame', 'entry', 'gift', 'special']);
  const clean = rewards.map((r) => {
    if (!r || typeof r.id !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(r.id) ||
        !allowed.has(r.type) || typeof r.name !== 'string' || !r.name.trim() || r.name.trim().length > 60) {
      throw new HttpsError('invalid-argument', 'Each reward needs a valid item ID, type and name. Coins are not allowed.');
    }
    return {
      id: r.id, type: r.type, name: r.name.trim(),
      description: typeof r.description === 'string' ? r.description.slice(0, 240) : '',
      assetId: typeof r.assetId === 'string' ? r.assetId.slice(0, 120) : null,
      durationDays: Number.isInteger(r.durationDays) && r.durationDays > 0 ? r.durationDays : null
    };
  });
  if (new Set(clean.map((r) => r.id)).size !== 7) {
    throw new HttpsError('invalid-argument', 'Each day must have a different reward item ID.');
  }
  await db.collection('appConfig').doc('dailySignIn').set({
    rewards: clean, updatedAt: FieldValue.serverTimestamp(), updatedBy: uid
  }, { merge: true });
  await db.collection('adminAuditLogs').add({
    action: 'daily_sign_in_rewards_configured', actorUid: uid,
    rewardIds: clean.map((r) => r.id), createdAt: FieldValue.serverTimestamp()
  });
  return { success: true };
});

exports.equipInventoryReward = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  const itemId = String(request.data.itemId || '');
  if (!/^[A-Za-z0-9_-]{1,160}$/.test(itemId)) throw new HttpsError('invalid-argument', 'Invalid inventory item.');
  const itemRef = db.collection('userInventory').doc(uid).collection('items').doc(itemId);
  const userRef = db.collection('users').doc(uid);
  await db.runTransaction(async (tx) => {
    const itemSnap = await tx.get(itemRef);
    if (!itemSnap.exists) throw new HttpsError('not-found', 'This item is not in your Backpack.');
    const item = itemSnap.data();
    if (!['frame', 'entry'].includes(item.type)) {
      throw new HttpsError('failed-precondition', 'This item cannot be equipped.');
    }
    const update = item.type === 'frame'
      ? { activeFrameId: item.itemId, activeFrameInventoryId: itemId }
      : { activeEntryEffectId: item.itemId, activeEntryInventoryId: itemId };
    tx.set(userRef, { ...update, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  });
  return { success: true };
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

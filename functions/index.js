const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

// Initialize the Admin SDK before loading modules that call getFirestore().
initializeApp();
const db = getFirestore();
const { normalizePublicIdentifier, assertActive, validateGeneratedIdDigits } = require('./identity_utils');
const { randomInt } = require('node:crypto');

function generatedNumericId(digits) {
  if (!Number.isInteger(digits) || digits < 3 || digits > 12) {
    throw new HttpsError('failed-precondition', 'The configured User ID length is invalid.');
  }
  const min = 10 ** (digits - 1);
  const max = 10 ** digits;
  return String(randomInt(min, max));
}

// Allocate the public ID and registry entry on the trusted server. This is
// deliberately independent of client profile edits/photo saves.
exports.ensureUserId = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  await assertActive(uid);
  const profileRef = db.collection('users').doc(uid);

  const userId = await db.runTransaction(async (tx) => {
    const profileSnap = await tx.get(profileRef);
    const profile = profileSnap.data() || {};
    const existingId = String(profile.userId || '').trim();

    if (existingId) {
      const registryRef = db.collection('userIds').doc(existingId);
      const registrySnap = await tx.get(registryRef);
      if (registrySnap.exists) {
        const registry = registrySnap.data() || {};
        if (registry.retired === true) {
          throw new HttpsError('failed-precondition', 'This User ID has been retired and cannot be reused.');
        }
        if (registry.uid !== uid) {
          throw new HttpsError('already-exists', 'The User ID registry conflicts with this profile.');
        }
        return existingId;
      }
      // Preserve legacy IDs when their registry entry is missing. Never
      // overwrite a tombstone: retired entries are permanent.
      tx.create(registryRef, {
        uid,
        createdAt: FieldValue.serverTimestamp(),
        restoredForExistingProfile: true,
      });
      return existingId;
    }

    const policySnap = await tx.get(db.collection('platformConfig').doc('identifierPolicy'));
    const configuredDigits = Number(policySnap.data()?.userIdDigits || 7);
    if (!Number.isInteger(configuredDigits) || configuredDigits < 3 || configuredDigits > 12) {
      throw new HttpsError('failed-precondition', 'The configured User ID length is invalid.');
    }

    const candidates = [];
    const refs = [];
    for (let i = 0; i < 30; i++) {
      const candidate = generatedNumericId(configuredDigits);
      if (candidates.includes(candidate)) continue;
      candidates.push(candidate);
      refs.push(db.collection('userIds').doc(candidate));
    }
    const snapshots = [];
    for (const ref of refs) snapshots.push(await tx.get(ref));
    const index = snapshots.findIndex((snap) => !snap.exists);
    if (index < 0) {
      throw new HttpsError('resource-exhausted', 'Could not allocate a User ID. Please try again.');
    }

    const allocatedId = candidates[index];
    tx.create(refs[index], {
      uid,
      createdAt: FieldValue.serverTimestamp(),
    });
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
  const receiverPublicId = normalizePublicIdentifier(request.data.receiverPublicId, 'User ID');
  const giftName = String(request.data.giftName || '').trim();
  const price = Number(request.data.price);
  if (!giftName || giftName.length > 40 || !allowedGiftPrices.has(price)) {
    throw new HttpsError('invalid-argument', 'Invalid receiver or gift details.');
  }
  const idSnap = await db.collection('userIds').doc(receiverPublicId).get();
  if (!idSnap.exists || idSnap.data()?.retired === true || typeof idSnap.data()?.uid !== 'string') throw new HttpsError('not-found', 'User ID was not found or is no longer active.');
  const receiverUid = idSnap.data().uid;
  await Promise.all([assertActive(senderUid), assertActive(receiverUid)]);
  const senderRef = db.collection('wallets').doc(senderUid);
  const receiverRef = db.collection('wallets').doc(receiverUid);
  const giftRef = db.collection('giftTransactions').doc();
  const crystalsAwarded = Math.floor(price * 0.20);
  await db.runTransaction(async (tx) => {
    const senderSnap = await tx.get(senderRef);
    const receiverSnap = senderUid === receiverUid ? senderSnap : await tx.get(receiverRef);
    const senderBanSnap = await tx.get(db.collection('accountBans').doc(senderUid));
    const receiverBanSnap = senderUid === receiverUid ? senderBanSnap : await tx.get(db.collection('accountBans').doc(receiverUid));
    if (senderBanSnap.data()?.active === true || receiverBanSnap.data()?.active === true) {
      throw new HttpsError('permission-denied', 'A restricted account cannot send or receive gifts.');
    }
    const sender = senderSnap.data() || {};
    const receiver = receiverSnap.data() || {};
    const senderBalance = Number(sender.ccBalance || 0);
    const diamondBalance = Number(receiver.diamondBalance || 0);
    const crystalBalance = Number(receiver.crystalBalance || 0);
    if (!Number.isSafeInteger(senderBalance) || senderBalance < price) throw new HttpsError('failed-precondition', 'Not enough CC balance.');
    if (!Number.isSafeInteger(diamondBalance) || !Number.isSafeInteger(crystalBalance) ||
        !Number.isSafeInteger(diamondBalance + price) || !Number.isSafeInteger(crystalBalance + crystalsAwarded)) {
      throw new HttpsError('failed-precondition', 'Wallet balance is invalid or exceeds the supported limit.');
    }
    // Gift recipient receives Diamonds 1:1. The company-funded 20% bonus
    // is credited separately as spendable Crystals, never as CC or Diamonds.
    const updatedSender = {
      ccBalance: senderBalance - price,
      updatedAt: FieldValue.serverTimestamp(),
    };
    const updatedReceiver = {
      diamondBalance: diamondBalance + price,
      crystalBalance: crystalBalance + crystalsAwarded,
      updatedAt: FieldValue.serverTimestamp(),
    };
    if (senderUid === receiverUid) {
      tx.set(senderRef, { ...updatedSender, ...updatedReceiver }, { merge: true });
    } else {
      tx.set(senderRef, updatedSender, { merge: true });
      tx.set(receiverRef, updatedReceiver, { merge: true });
    }
    const createdAt = FieldValue.serverTimestamp();
    tx.set(giftRef, {
      senderUid, receiverUid, receiverPublicId, giftName, price,
      diamonds: price, recipientCreditDiamonds: price,
      crystalsAwarded, crystalBonusRate: 0.20,
      createdAt,
    });
    tx.set(db.collection('walletTransactions').doc(), {
      type: 'gift_sent', uid: senderUid, counterpartyUid: receiverUid,
      amountCC: -price, referenceId: giftRef.id, createdAt,
    });
    tx.set(db.collection('walletTransactions').doc(), {
      type: senderUid === receiverUid ? 'gift_self_received' : 'gift_received',
      uid: receiverUid, counterpartyUid: senderUid,
      amountCC: 0, amountDiamonds: price, amountCrystals: crystalsAwarded,
      referenceId: giftRef.id, createdAt,
    });
    tx.set(db.collection('crystalTransactions').doc(), {
      uid: receiverUid, type: 'gift_bonus_credit', amount: crystalsAwarded,
      giftTransactionId: giftRef.id, source: 'company_gift_bonus', createdAt,
    });
  });
  return {
    success: true, giftTransactionId: giftRef.id, price,
    diamonds: price, recipientCreditDiamonds: price, crystalsAwarded,
  };
});

// Convert spendable Crystals into the main CC balance at the confirmed 1:1 rate.
exports.redeemCrystals = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  await assertActive(uid);
  const amount = Number(request.data.amount);
  if (!Number.isSafeInteger(amount) || amount <= 0) {
    throw new HttpsError('invalid-argument', 'Enter a valid positive whole-number Crystal amount.');
  }
  const walletRef = db.collection('wallets').doc(uid);
  const redemptionRef = db.collection('crystalRedemptions').doc();
  await db.runTransaction(async (tx) => {
    const walletSnap = await tx.get(walletRef);
    const banSnap = await tx.get(db.collection('accountBans').doc(uid));
    if (banSnap.data()?.active === true) throw new HttpsError('permission-denied', 'This account is restricted.');
    const wallet = walletSnap.data() || {};
    const crystals = Number(wallet.crystalBalance || 0);
    const cc = Number(wallet.ccBalance || 0);
    if (!Number.isSafeInteger(crystals) || !Number.isSafeInteger(cc) ||
        crystals < amount || !Number.isSafeInteger(cc + amount)) {
      throw new HttpsError('failed-precondition', 'Insufficient Crystal balance or invalid wallet balance.');
    }
    tx.set(walletRef, {
      crystalBalance: crystals - amount,
      ccBalance: cc + amount,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    const createdAt = FieldValue.serverTimestamp();
    tx.create(redemptionRef, {
      uid, crystalsDebited: amount, ccCredited: amount, rate: 1,
      status: 'completed', createdAt,
    });
    tx.set(db.collection('crystalTransactions').doc(), {
      uid, type: 'crystal_redeemed', amount: -amount,
      referenceId: redemptionRef.id, createdAt,
    });
    tx.set(db.collection('walletTransactions').doc(), {
      uid, type: 'crystal_to_cc_conversion', amountCC: amount,
      amountCrystals: -amount, referenceId: redemptionRef.id, createdAt,
    });
  });
  return { success: true, crystalsRedeemed: amount, ccCredited: amount, rate: 1 };
});

exports.followUser = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const followerUid = request.auth.uid;
  const targetPublicId = normalizePublicIdentifier(request.data.targetPublicId, 'User ID');
  
  const targetSnap = await db.collection('userIds').doc(targetPublicId).get();
  if (!targetSnap.exists || targetSnap.data()?.retired === true || typeof targetSnap.data()?.uid !== 'string') throw new HttpsError('not-found', 'User ID was not found or is no longer active.');
  const targetUid = targetSnap.data().uid;
  await Promise.all([assertActive(followerUid), assertActive(targetUid)]);
  if (targetUid === followerUid) throw new HttpsError('failed-precondition', 'You cannot follow yourself.');
  const [targetProfileSnap, followerProfileSnap] = await Promise.all([db.collection('users').doc(targetUid).get(), db.collection('users').doc(followerUid).get()]);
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
  const targetPublicId = normalizePublicIdentifier(request.data.targetPublicId, 'User ID');
  const targetSnap = await db.collection('userIds').doc(targetPublicId).get();
  if (!targetSnap.exists || targetSnap.data()?.retired === true || typeof targetSnap.data()?.uid !== 'string') throw new HttpsError('not-found', 'User ID was not found or is no longer active.');
  const targetUid = targetSnap.data().uid;
  await Promise.all([assertActive(followerUid), assertActive(targetUid)]);
  const followingRef = db.collection('follows').doc(followerUid).collection('following').doc(targetUid);
  const followerRef = db.collection('follows').doc(targetUid).collection('followers').doc(followerUid);
  await db.runTransaction(async (tx) => {
    const existing = await tx.get(followingRef);
    if (!existing.exists) return;
    tx.delete(followingRef); tx.delete(followerRef);
    tx.set(db.collection('users').doc(followerUid), { followingCount: FieldValue.increment(-1) }, { merge: true });
    tx.set(db.collection('users').doc(targetUid), { followerCount: FieldValue.increment(-1) }, { merge: true });
  });
  return { success: true, following: false };
});

exports.recordProfileVisit = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const visitorUid = request.auth.uid;
  const targetPublicId = normalizePublicIdentifier(request.data.targetPublicId, 'User ID');
  const targetSnap = await db.collection('userIds').doc(targetPublicId).get();
  if (!targetSnap.exists || targetSnap.data()?.retired === true || typeof targetSnap.data()?.uid !== 'string') throw new HttpsError('not-found', 'User ID was not found or is no longer active.');
  const targetUid = targetSnap.data().uid;
  await Promise.all([assertActive(visitorUid), assertActive(targetUid)]);
  if (targetUid === visitorUid) return { success: true, selfVisit: true };
  const [visitorProfile, targetProfile] = await Promise.all([db.collection('users').doc(visitorUid).get(), db.collection('users').doc(targetUid).get()]);
  const visitRef = db.collection('profileVisitors').doc(targetUid).collection('visits').doc(visitorUid);
  await db.runTransaction(async (tx) => {
    const previous = await tx.get(visitRef);
    tx.set(visitRef, {
      visitorUid, visitorName: String(visitorProfile.data()?.name || 'Chippi Party User'),
      visitorUserId: String(visitorProfile.data()?.userId || ''),
      visitorImageBase64: String(visitorProfile.data()?.imageBase64 || ''),
      visitedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    if (!previous.exists) tx.set(db.collection('users').doc(targetUid), { profileVisitCount: FieldValue.increment(1) }, { merge: true });
  });
  return { success: true, visitedUser: String(targetProfile.data()?.name || 'User') };
});

exports.registerReferral = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const newUid = request.auth.uid;
  const referrerPublicId = normalizePublicIdentifier(request.data.referrerPublicId, 'Referral ID');
  
  const referrerSnap = await db.collection('userIds').doc(referrerPublicId).get();
  if (!referrerSnap.exists || referrerSnap.data()?.retired === true || typeof referrerSnap.data()?.uid !== 'string') throw new HttpsError('not-found', 'Referral user was not found or is no longer active.');
  const referrerUid = referrerSnap.data().uid;
  await Promise.all([assertActive(newUid), assertActive(referrerUid)]);
  if (referrerUid === newUid) throw new HttpsError('failed-precondition', 'You cannot use your own referral ID.');
  const referralRef = db.collection('referrals').doc(newUid);
  await db.runTransaction(async (tx) => {
    const existing = await tx.get(referralRef);
    if (existing.exists) throw new HttpsError('already-exists', 'A referral has already been attached to this account.');
    tx.set(referralRef, { invitedUid: newUid, referrerUid, referrerPublicId, status: 'pending_review', createdAt: FieldValue.serverTimestamp() });
    tx.set(db.collection('adminAuditLogs').doc(), { action: 'referral_registered', actorUid: newUid, targetUid: referrerUid, createdAt: FieldValue.serverTimestamp() });
  });
  return { success: true, status: 'pending_review' };
});

exports.submitSupportTicket = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await assertActive(request.auth.uid);
  const category = String(request.data.category || '').trim();
  const message = String(request.data.message || '').trim();
  if (!['Account', 'Audio Room', 'Gift or Wallet', 'Safety', 'Feedback', 'Other'].includes(category) || message.length < 10 || message.length > 2000) {
    throw new HttpsError('invalid-argument', 'Choose a category and enter 10 to 2000 characters.');
  }
  const ref = await db.collection('supportTickets').add({ userUid: request.auth.uid, category, message, status: 'open', createdAt: FieldValue.serverTimestamp() });
  return { success: true, ticketId: ref.id };
});

exports.requestDiamondExchange = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  await assertActive(uid);
  const roleSnap = await db.collection('platformRoles').doc(uid).get();
  if (String(roleSnap.data()?.role || '') !== 'Host') throw new HttpsError('permission-denied', 'Only approved Hosts can request Diamond Exchange.');
  const walletRef = db.collection('wallets').doc(uid);
  const requestRef = db.collection('diamondExchangeRequests').doc();
  await db.runTransaction(async (tx) => {
    const walletSnap = await tx.get(walletRef);
    const banSnap = await tx.get(db.collection('accountBans').doc(uid));
    if (banSnap.data()?.active === true) throw new HttpsError('permission-denied', 'This account is restricted.');
    const wallet = walletSnap.data() || {};
    const diamonds = Number(wallet.diamondBalance || 0);
    if (!Number.isSafeInteger(diamonds) || diamonds < 100000) throw new HttpsError('failed-precondition', 'At least 100,000 Diamonds are required.');
    const pending = await tx.get(db.collection('diamondExchangeRequests').where('uid', '==', uid).where('status', '==', 'pending').limit(1));
    if (!pending.empty) throw new HttpsError('already-exists', 'You already have a pending exchange request.');
    tx.create(requestRef, { uid, diamondsRequested: diamonds, grossUsdEstimate: Number((diamonds / 100000 * 0.81).toFixed(2)), hostUsdEstimate: Number((diamonds / 100000 * 0.71).toFixed(2)), agencyUsdEstimate: Number((diamonds / 100000 * 0.10).toFixed(2)), status: 'pending', createdAt: FieldValue.serverTimestamp() });
  });
  return { success: true, requestId: requestRef.id, status: 'pending' };
});

// Owner-controlled numeric length for automatically generated public IDs.
// Manually assigned IDs may still be any valid Unicode identifier.
exports.ownerSetPublicIdPolicy = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await requireOwner(request.auth.uid);
  const userIdDigits = validateGeneratedIdDigits(request.data?.userIdDigits, 'User ID length');
  const roomIdDigits = validateGeneratedIdDigits(request.data?.roomIdDigits, 'Room ID length');
  const ref = db.collection('platformConfig').doc('identifierPolicy');
  const auditRef = db.collection('adminAuditLogs').doc();
  await db.runTransaction(async (tx) => {
    const oldSnap = await tx.get(ref);
    tx.set(ref, {
      userIdDigits,
      roomIdDigits,
      updatedAt: FieldValue.serverTimestamp(),
      updatedBy: request.auth.uid,
    }, { merge: true });
    tx.set(auditRef, {
      action: 'owner_changed_public_id_policy',
      actorUid: request.auth.uid,
      oldUserIdDigits: Number(oldSnap.data()?.userIdDigits || 7),
      oldRoomIdDigits: Number(oldSnap.data()?.roomIdDigits || 7),
      userIdDigits,
      roomIdDigits,
      createdAt: FieldValue.serverTimestamp(),
    });
  });
  return { success: true, userIdDigits, roomIdDigits };
});

// Owner-only identifier administration. User and Room IDs use separate registries.
async function requireOwner(uid) {
  await assertActive(uid);
  const roleSnap = await db.collection('platformRoles').doc(uid).get();
  if (String(roleSnap.data()?.role || '').toLowerCase() !== 'owner') throw new HttpsError('permission-denied', 'Only the Owner can change public identifiers.');
}
function validatePublicIdentifier(value, label) {
  return normalizePublicIdentifier(value, label);
}

exports.ownerSetUserId = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await requireOwner(request.auth.uid);
  const currentPublicId = validatePublicIdentifier(request.data.targetPublicId, 'Current User ID');
  const newId = validatePublicIdentifier(request.data.userId, 'New User ID');
  const currentRegistryRef = db.collection('userIds').doc(currentPublicId);
  const newRegistryRef = db.collection('userIds').doc(newId);
  const auditRef = db.collection('adminAuditLogs').doc();
  let targetUid = '';
  await db.runTransaction(async (tx) => {
    const currentRegistrySnap = await tx.get(currentRegistryRef);
    if (!currentRegistrySnap.exists || typeof currentRegistrySnap.data()?.uid !== 'string') {
      throw new HttpsError('not-found', 'Current User ID was not found.');
    }
    targetUid = currentRegistrySnap.data().uid;
    const profileRef = db.collection('users').doc(targetUid);
    const newRegistrySnap = await tx.get(newRegistryRef);
    const profileSnap = await tx.get(profileRef);
    if (!profileSnap.exists) throw new HttpsError('not-found', 'User profile was not found.');
    if (newRegistrySnap.exists && (newRegistrySnap.data()?.retired === true || newRegistrySnap.data()?.uid !== targetUid)) {
      throw new HttpsError('already-exists', 'This User ID is already assigned.');
    }
    const oldId = String(profileSnap.data()?.userId || '');
    if (oldId !== currentPublicId) {
      throw new HttpsError('aborted', 'The User ID changed. Refresh and try again.');
    }
    tx.set(newRegistryRef, { uid: targetUid, assignedBy: request.auth.uid, updatedAt: FieldValue.serverTimestamp() });
    if (currentPublicId !== newId) {
      // Retire the old public ID permanently; never make it available to another account.
      tx.update(currentRegistryRef, {
        uid: FieldValue.delete(),
        retired: true,
        retiredAt: FieldValue.serverTimestamp(),
        retiredBy: request.auth.uid,
      });
    }
    tx.set(profileRef, { userId: newId, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    tx.set(auditRef, { action: 'owner_changed_user_id', actorUid: request.auth.uid, targetUid, oldId, newId, createdAt: FieldValue.serverTimestamp() });
  });
  await assertActive(targetUid);
  return { success: true, userId: newId };
});

exports.ownerSetRoomId = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await requireOwner(request.auth.uid);
  const currentPublicId = validatePublicIdentifier(request.data.currentRoomId, 'Current Room ID');
  const newId = validatePublicIdentifier(request.data.roomId, 'New Room ID');
  const currentRegistryRef = db.collection('roomIds').doc(currentPublicId);
  const newRegistryRef = db.collection('roomIds').doc(newId);
  const auditRef = db.collection('adminAuditLogs').doc();
  let roomDocId = '';
  await db.runTransaction(async (tx) => {
    const currentRegistrySnap = await tx.get(currentRegistryRef);
    if (!currentRegistrySnap.exists || typeof currentRegistrySnap.data()?.roomDocId !== 'string') {
      throw new HttpsError('not-found', 'Current Room ID was not found.');
    }
    roomDocId = currentRegistrySnap.data().roomDocId;
    const roomRef = db.collection('audioRooms').doc(roomDocId);
    const newRegistrySnap = await tx.get(newRegistryRef);
    const roomSnap = await tx.get(roomRef);
    if (!roomSnap.exists) throw new HttpsError('not-found', 'Audio room was not found.');
    if (newRegistrySnap.exists && (newRegistrySnap.data()?.retired === true || newRegistrySnap.data()?.roomDocId !== roomDocId)) {
      throw new HttpsError('already-exists', 'This Room ID is already assigned.');
    }
    const oldId = String(roomSnap.data()?.publicRoomId || '');
    if (oldId !== currentPublicId) {
      throw new HttpsError('aborted', 'The Room ID changed. Refresh and try again.');
    }
    tx.set(newRegistryRef, { roomDocId, hostUid: roomSnap.data()?.hostUid || '', assignedBy: request.auth.uid, updatedAt: FieldValue.serverTimestamp() });
    if (currentPublicId !== newId) {
      // Keep a tombstone so an old Room ID can never be reassigned.
      tx.update(currentRegistryRef, {
        roomDocId: FieldValue.delete(),
        hostUid: FieldValue.delete(),
        retired: true,
        retiredAt: FieldValue.serverTimestamp(),
        retiredBy: request.auth.uid,
      });
    }
    tx.update(roomRef, { publicRoomId: newId, updatedAt: FieldValue.serverTimestamp() });
    tx.set(auditRef, { action: 'owner_changed_room_id', actorUid: request.auth.uid, roomDocId, oldId, newId, createdAt: FieldValue.serverTimestamp() });
  });
  return { success: true, roomId: newId };
});

// Load Owner role and account administration callables.
Object.assign(exports, require('./owner_admin'));
Object.assign(exports, require('./coin_treasury'));

const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const db = getFirestore();
const { normalizePublicIdentifier, assertActive, isActiveUserIdRegistryEntry } = require('./identity_utils');

async function roleOf(uid) {
  const snap = await db.collection('platformRoles').doc(uid).get();
  return snap.data() || { role: 'User' };
}

exports.ownerMintCc = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const ownerUid = request.auth.uid;
  await assertActive(ownerUid);
  const ownerRole = await roleOf(ownerUid);
  if (String(ownerRole.role || '').toLowerCase() !== 'owner') throw new HttpsError('permission-denied', 'Only the Owner can mint CC.');
  const amount = Number(request.data.amount);
  const reason = String(request.data.reason || '').trim().slice(0, 240);
  if (!Number.isSafeInteger(amount) || amount <= 0 || amount > 1000000000) {
    throw new HttpsError('invalid-argument', 'Enter a positive whole CC amount (maximum 1,000,000,000).');
  }
  if (reason.length < 3) throw new HttpsError('invalid-argument', 'Enter a reason for minting CC.');
  const treasuryRef = db.collection('ccTreasury').doc('main');
  const ledgerRef = db.collection('ccSupplyLedger').doc();
  const auditRef = db.collection('adminAuditLogs').doc();
  let newBalance = 0;
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(treasuryRef);
    const treasury = snap.data() || {};
    const current = Number(treasury.balance || 0);
    if (!Number.isSafeInteger(current) || current < 0 || current + amount > Number.MAX_SAFE_INTEGER) {
      throw new HttpsError('failed-precondition', 'Treasury balance is invalid or exceeds the safe limit.');
    }
    newBalance = current + amount;
    tx.set(treasuryRef, { balance: newBalance, totalMinted: Number(treasury.totalMinted || 0) + amount, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    tx.create(ledgerRef, { type: 'mint', amount, balanceAfter: newBalance, actorUid: ownerUid, reason, createdAt: FieldValue.serverTimestamp() });
    tx.create(auditRef, { action: 'owner_minted_cc', actorUid: ownerUid, amount, reason, createdAt: FieldValue.serverTimestamp() });
  });
  return { success: true, minted: amount, treasuryBalance: newBalance };
});

exports.getCcTreasurySummary = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await assertActive(request.auth.uid);
  const role = await roleOf(request.auth.uid);
  if (String(role.role || '').toLowerCase() !== 'owner') throw new HttpsError('permission-denied', 'Only the Owner can view the CC Treasury.');
  const snap = await db.collection('ccTreasury').doc('main').get();
  const d = snap.data() || {};
  return { balance: Number(d.balance || 0), totalMinted: Number(d.totalMinted || 0) };
});

exports.transferCc = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const senderUid = request.auth.uid;
  await assertActive(senderUid);
  const amount = Number(request.data.amount);
  const recipientPublicId = normalizePublicIdentifier(request.data.recipientPublicId, 'User ID');
  const note = String(request.data.note || '').trim().slice(0, 160);
  if (!Number.isSafeInteger(amount) || amount <= 0 || amount > 100000000) {
    throw new HttpsError('invalid-argument', 'Enter a positive whole CC amount.');
  }
  
  const idSnap = await db.collection('userIds').doc(recipientPublicId).get();
  if (!idSnap.exists || !isActiveUserIdRegistryEntry(idSnap.data())) throw new HttpsError('not-found', 'Recipient User ID was not found or is no longer active.');
  const recipientUid = idSnap.data().uid;
  if (recipientUid === senderUid) throw new HttpsError('failed-precondition', 'You cannot transfer CC to yourself.');
  await assertActive(recipientUid);
  const [senderRole, recipientRole] = await Promise.all([roleOf(senderUid), roleOf(recipientUid)]);
  const sr = String(senderRole.role || 'User');
  const rr = String(recipientRole.role || 'User');
  const permitted = {
    Owner: ['Manager', 'Super Admin'],
    Manager: ['Super Admin', 'Seller'],
    'Super Admin': ['Seller'],
    Seller: ['User'],
  };
  if (!(permitted[sr] || []).includes(rr)) throw new HttpsError('permission-denied', 'This role cannot transfer CC to the selected recipient role.');
  if (sr !== 'Owner' && String(recipientRole.parentUid || '') !== senderUid) {
    throw new HttpsError('permission-denied', 'You can only distribute CC to accounts directly assigned under you.');
  }
  const senderWallet = db.collection('wallets').doc(senderUid);
  const recipientWallet = db.collection('wallets').doc(recipientUid);
  const treasuryRef = db.collection('ccTreasury').doc('main');
  const txRef = db.collection('walletTransactions').doc();
  const auditRef = db.collection('adminAuditLogs').doc();
  let senderBalanceAfter = 0;
  let recipientBalanceAfter = 0;
  await db.runTransaction(async (tx) => {
    const recipientSnap = await tx.get(recipientWallet);
    const senderBanSnap = await tx.get(db.collection('accountBans').doc(senderUid));
    const recipientBanSnap = await tx.get(db.collection('accountBans').doc(recipientUid));
    if (senderBanSnap.data()?.active === true || recipientBanSnap.data()?.active === true) {
      throw new HttpsError('permission-denied', 'A restricted account cannot transfer or receive CC.');
    }
    const recipientBalance = Number(recipientSnap.data()?.ccBalance || 0);
    if (!Number.isSafeInteger(recipientBalance) || recipientBalance < 0 || recipientBalance + amount > Number.MAX_SAFE_INTEGER) {
      throw new HttpsError('failed-precondition', 'Recipient wallet balance is invalid.');
    }
    if (sr === 'Owner') {
      const treasurySnap = await tx.get(treasuryRef);
      const treasuryBalance = Number(treasurySnap.data()?.balance || 0);
      if (!Number.isSafeInteger(treasuryBalance) || treasuryBalance < amount) throw new HttpsError('failed-precondition', 'Not enough CC in Owner Treasury.');
      senderBalanceAfter = treasuryBalance - amount;
      tx.set(treasuryRef, { balance: senderBalanceAfter, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    } else {
      const senderSnap = await tx.get(senderWallet);
      const senderBalance = Number(senderSnap.data()?.ccBalance || 0);
      if (!Number.isSafeInteger(senderBalance) || senderBalance < amount) throw new HttpsError('failed-precondition', 'Not enough CC in your wallet.');
      senderBalanceAfter = senderBalance - amount;
      tx.set(senderWallet, { ccBalance: senderBalanceAfter, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    }
    recipientBalanceAfter = recipientBalance + amount;
    tx.set(recipientWallet, { ccBalance: recipientBalanceAfter, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    tx.create(txRef, { type: 'cc_distribution_received', uid: recipientUid, counterpartyUid: senderUid, amountCC: amount, note, createdAt: FieldValue.serverTimestamp() });
    tx.create(db.collection('walletTransactions').doc(), { type: 'cc_distribution_sent', uid: senderUid, counterpartyUid: recipientUid, amountCC: -amount, note, createdAt: FieldValue.serverTimestamp() });
    tx.create(auditRef, { action: 'cc_distributed', actorUid: senderUid, targetUid: recipientUid, senderRole: sr, recipientRole: rr, amount, note, createdAt: FieldValue.serverTimestamp() });
  });
  return { success: true, amount, recipientPublicId, recipientBalance: recipientBalanceAfter, senderBalance: senderBalanceAfter };
});

exports.getCcSupplyLedger = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await assertActive(request.auth.uid);
  const role = await roleOf(request.auth.uid);
  if (String(role.role || '').toLowerCase() !== 'owner') throw new HttpsError('permission-denied', 'Only the Owner can view the CC supply ledger.');
  const snap = await db.collection('ccSupplyLedger').orderBy('createdAt', 'desc').limit(50).get();
  return {
    entries: snap.docs.map((doc) => {
      const d = doc.data();
      return {
        id: doc.id,
        type: String(d.type || ''),
        amount: Number(d.amount || 0),
        balanceAfter: Number(d.balanceAfter || 0),
        reason: String(d.reason || ''),
        createdAt: d.createdAt?.toDate?.().toISOString?.() || null,
      };
    }),
  };
});

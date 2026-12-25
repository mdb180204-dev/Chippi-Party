const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { canManageRole, ASSIGNABLE_ROLES } = require('./role-policy');
const db = getFirestore();

exports.assignPlatformRole = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const actorUid = request.auth.uid;
  const targetPublicId = String(request.data?.targetPublicId || '').trim();
  const targetRole = String(request.data?.role || '').trim();
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(targetPublicId) || !ASSIGNABLE_ROLES.includes(targetRole)) {
    throw new HttpsError('invalid-argument', 'Enter a valid User ID and assignable role.');
  }
  const idSnap = await db.collection('userIds').doc(targetPublicId).get();
  if (!idSnap.exists || typeof idSnap.data()?.uid !== 'string') throw new HttpsError('not-found', 'User ID was not found.');
  const targetUid = idSnap.data().uid;
  if (targetUid === actorUid) throw new HttpsError('failed-precondition', 'You cannot assign a role to yourself.');
  const roleRef = db.collection('platformRoles').doc(targetUid);
  const auditRef = db.collection('adminAuditLogs').doc();
  await db.runTransaction(async (tx) => {
    const actorSnap = await tx.get(db.collection('platformRoles').doc(actorUid));
    const targetSnap = await tx.get(roleRef);
    const actorRole = String(actorSnap.data()?.role || 'User');
    if (!canManageRole(actorRole, targetRole)) throw new HttpsError('permission-denied', 'You cannot assign this platform role.');
    const current = targetSnap.data() || {};
    if (current.role && current.role !== 'User') throw new HttpsError('failed-precondition', 'This account already has a platform role.');
    tx.set(roleRef, { uid: targetUid, role: targetRole, parentUid: actorUid, assignedBy: actorUid, assignedAt: FieldValue.serverTimestamp() });
    tx.create(auditRef, { action: 'PLATFORM_ROLE_ASSIGNED', actorUid, targetUid, targetPublicId, targetRole, createdAt: FieldValue.serverTimestamp() });
  });
  return { success: true, uid: targetUid, role: targetRole };
});

exports.removePlatformRole = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const actorUid = request.auth.uid;
  const targetPublicId = String(request.data?.targetPublicId || '').trim();
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(targetPublicId)) throw new HttpsError('invalid-argument', 'Enter a valid User ID.');
  const idSnap = await db.collection('userIds').doc(targetPublicId).get();
  if (!idSnap.exists || typeof idSnap.data()?.uid !== 'string') throw new HttpsError('not-found', 'User ID was not found.');
  const targetUid = idSnap.data().uid;
  if (targetUid === actorUid) throw new HttpsError('failed-precondition', 'You cannot remove your own role.');
  const roleRef = db.collection('platformRoles').doc(targetUid);
  const auditRef = db.collection('adminAuditLogs').doc();
  let removedRole = '';
  await db.runTransaction(async (tx) => {
    const actorSnap = await tx.get(db.collection('platformRoles').doc(actorUid));
    const targetSnap = await tx.get(roleRef);
    if (!targetSnap.exists) throw new HttpsError('not-found', 'This account has no assigned platform role.');
    const actorRole = String(actorSnap.data()?.role || 'User');
    const target = targetSnap.data() || {};
    removedRole = String(target.role || '');
    if (!canManageRole(actorRole, removedRole) || (actorRole !== 'Owner' && target.assignedBy !== actorUid)) {
      throw new HttpsError('permission-denied', 'You cannot remove this platform role.');
    }
    const reports = await tx.get(db.collection('platformRoles').where('parentUid', '==', targetUid).limit(1));
    if (!reports.empty) throw new HttpsError('failed-precondition', 'Reassign or remove this role’s direct reports first.');
    tx.delete(roleRef);
    tx.create(auditRef, { action: 'PLATFORM_ROLE_REMOVED', actorUid, targetUid, removedRole, createdAt: FieldValue.serverTimestamp() });
  });
  return { success: true, removedRole };
});

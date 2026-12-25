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

// Managers and the App Owner may reassign public IDs after a user feedback request.
// Firebase Auth UIDs and internal Firestore document IDs are never changed.
exports.reassignPublicIdentifier = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const actorUid = request.auth.uid;
  const identifierType = String(request.data?.identifierType || '').trim();
  const currentPublicId = String(request.data?.currentPublicId || '').trim();
  const newPublicId = String(request.data?.newPublicId || '').trim();
  const feedbackTicketId = String(request.data?.feedbackTicketId || '').trim();

  if (!['user', 'room'].includes(identifierType) ||
      !/^[\\p{L}\\p{N}_ -]{1,32}$/u.test(currentPublicId) ||
      !/^[\\p{L}\\p{N}_ -]{1,32}$/u.test(newPublicId) ||
      !/^[A-Za-z0-9_-]{1,128}$/.test(feedbackTicketId)) {
    throw new HttpsError('invalid-argument', 'A valid feedback ticket, current ID and new ID are required.');
  }
  if (currentPublicId === newPublicId) {
    return { success: true, unchanged: true, publicId: currentPublicId };
  }

  const registryCollection = identifierType === 'user' ? 'userIds' : 'roomIds';
  const registryField = identifierType === 'user' ? 'userId' : 'publicRoomId';
  const registryTargetField = identifierType === 'user' ? 'uid' : 'roomDocId';
  const oldRegistryRef = db.collection(registryCollection).doc(currentPublicId);
  const newRegistryRef = db.collection(registryCollection).doc(newPublicId);
  const actorRoleRef = db.collection('platformRoles').doc(actorUid);
  const feedbackRef = db.collection('supportTickets').doc(feedbackTicketId);
  const auditRef = db.collection('adminAuditLogs').doc();

  const result = await db.runTransaction(async (tx) => {
    const actorSnap = await tx.get(actorRoleRef);
    const feedbackSnap = await tx.get(feedbackRef);
    const actorRole = String(actorSnap.data()?.role || 'User');
    if (!['Owner', 'Manager'].includes(actorRole)) {
      throw new HttpsError('permission-denied', 'Only the App Owner or a Manager can change public IDs.');
    }
    const feedback = feedbackSnap.data() || {};
    if (!feedbackSnap.exists || feedback.category !== 'Feedback' ||
        !/(user\\s*id|room\\s*(number|no\\.?)|আইডি|রুম)/iu.test(String(feedback.message || '')) ||
        !['open', 'in_progress'].includes(String(feedback.status || ''))) {
      throw new HttpsError('failed-precondition', 'An open User ID or Room Number feedback ticket is required.');
    }

    const oldRegistrySnap = await tx.get(oldRegistryRef);
    const newRegistrySnap = await tx.get(newRegistryRef);
    if (!oldRegistrySnap.exists) {
      throw new HttpsError('not-found', 'The current public ID was not found.');
    }
    if (newRegistrySnap.exists) {
      throw new HttpsError('already-exists', 'That public ID is already in use.');
    }

    const targetKey = String(oldRegistrySnap.data()?.[registryTargetField] || '');
    if (!targetKey) throw new HttpsError('failed-precondition', 'The current public ID registry is invalid.');
    const targetRef = identifierType === 'user'
      ? db.collection('users').doc(targetKey)
      : db.collection('audioRooms').doc(targetKey);
    const targetSnap = await tx.get(targetRef);
    if (!targetSnap.exists || String(targetSnap.data()?.[registryField] || '') !== currentPublicId) {
      throw new HttpsError('failed-precondition', 'The current public ID does not match its account or room.');
    }

    tx.set(newRegistryRef, {
      [registryTargetField]: targetKey,
      createdAt: FieldValue.serverTimestamp(),
      changedBy: actorUid
    });
    tx.delete(oldRegistryRef);
    tx.update(targetRef, {
      [registryField]: newPublicId,
      updatedAt: FieldValue.serverTimestamp()
    });
    tx.update(feedbackRef, {
      status: 'resolved',
      resolvedBy: actorUid,
      resolvedAt: FieldValue.serverTimestamp(),
      resolution: identifierType === 'user' ? 'USER_PUBLIC_ID_CHANGED' : 'ROOM_PUBLIC_NUMBER_CHANGED',
      previousPublicId: currentPublicId,
      assignedPublicId: newPublicId
    });
    tx.create(auditRef, {
      action: identifierType === 'user' ? 'USER_PUBLIC_ID_CHANGED' : 'ROOM_PUBLIC_NUMBER_CHANGED',
      actorUid,
      targetKey,
      feedbackTicketId,
      oldPublicId: currentPublicId,
      newPublicId,
      reason: 'USER_FEEDBACK',
      createdAt: FieldValue.serverTimestamp()
    });
    return { success: true, publicId: newPublicId, identifierType };
  });

  return result;
});

exports.listPublicIdFeedbackTickets = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const actorSnap = await db.collection('platformRoles').doc(request.auth.uid).get();
  const role = String(actorSnap.data()?.role || 'User');
  if (!['Owner', 'Manager'].includes(role)) {
    throw new HttpsError('permission-denied', 'Only the App Owner or a Manager can review ID feedback.');
  }
  const snap = await db.collection('supportTickets')
    .where('category', '==', 'Feedback')
    .limit(200).get();
  return {
    tickets: snap.docs
      .filter(d => ['open', 'in_progress'].includes(String(d.data().status || '')) &&
        /(user\s*id|room\s*(number|no\.?)|আইডি|রুম)/iu.test(String(d.data().message || '')))
      .sort((a, b) => (b.data().createdAt?.toMillis?.() || 0) - (a.data().createdAt?.toMillis?.() || 0))
      .slice(0, 50)
      .map(d => ({
        ticketId: d.id,
        userUid: String(d.data().userUid || ''),
        message: String(d.data().message || ''),
        createdAt: d.data().createdAt?.toMillis?.() || null
      }))
  };
});

const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const db = getFirestore();
const CONFIG_ID = 'global';
const ALLOWED_CATEGORIES = new Set(['Boss Room', 'Chippi Room', 'Birthday Room']);
const ALLOWED_SEATS = new Set([3, 5, 10, 16, 20, 30]);

async function requireOwner(uid) {
  const role = await db.collection('platformRoles').doc(uid).get();
  if (!role.exists || role.data()?.role !== 'Owner') {
    throw new HttpsError('permission-denied', 'Only the Owner can manage platform settings.');
  }
}

function validateSettings(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) {
    throw new HttpsError('invalid-argument', 'Settings must be an object.');
  }
  const allowed = new Set(['maintenance', 'rooms', 'profile', 'support']);
  for (const key of Object.keys(input)) {
    if (!allowed.has(key)) throw new HttpsError('invalid-argument', `Unsupported settings section: ${key}`);
  }
  const clean = {};
  if (input.maintenance !== undefined) {
    const value = input.maintenance;
    if (!value || typeof value !== 'object' || Array.isArray(value) ||
        Object.keys(value).some(k => !['enabled', 'message'].includes(k)) ||
        (value.enabled !== undefined && typeof value.enabled !== 'boolean') ||
        (value.message !== undefined && (typeof value.message !== 'string' || value.message.length > 240))) {
      throw new HttpsError('invalid-argument', 'Invalid maintenance settings.');
    }
    clean.maintenance = value;
  }
  if (input.rooms !== undefined) {
    const value = input.rooms;
    if (!value || typeof value !== 'object' || Array.isArray(value) ||
        Object.keys(value).some(k => !['creationEnabled', 'allowedCategories', 'allowedSeatCounts'].includes(k)) ||
        (value.creationEnabled !== undefined && typeof value.creationEnabled !== 'boolean') ||
        (value.allowedCategories !== undefined && (!Array.isArray(value.allowedCategories) || value.allowedCategories.length < 1 || value.allowedCategories.some(v => !ALLOWED_CATEGORIES.has(v)))) ||
        (value.allowedSeatCounts !== undefined && (!Array.isArray(value.allowedSeatCounts) || value.allowedSeatCounts.length < 1 || value.allowedSeatCounts.some(v => !ALLOWED_SEATS.has(v))))) {
      throw new HttpsError('invalid-argument', 'Invalid room settings.');
    }
    clean.rooms = value;
  }
  if (input.profile !== undefined) {
    const value = input.profile;
    if (!value || typeof value !== 'object' || Array.isArray(value) ||
        Object.keys(value).some(k => k !== 'maxPhotoBytes') ||
        (value.maxPhotoBytes !== undefined && (!Number.isInteger(value.maxPhotoBytes) || value.maxPhotoBytes < 1024 || value.maxPhotoBytes > 5 * 1024 * 1024))) {
      throw new HttpsError('invalid-argument', 'Invalid profile settings. Photo limit cannot exceed 5 MB.');
    }
    clean.profile = value;
  }
  if (input.support !== undefined) {
    const value = input.support;
    if (!value || typeof value !== 'object' || Array.isArray(value) ||
        Object.keys(value).some(k => k !== 'contactText') ||
        (value.contactText !== undefined && (typeof value.contactText !== 'string' || value.contactText.length > 500))) {
      throw new HttpsError('invalid-argument', 'Invalid support settings.');
    }
    clean.support = value;
  }
  return clean;
}

exports.getPlatformConfig = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  await requireOwner(request.auth.uid);
  const snap = await db.collection('platformConfig').doc(CONFIG_ID).get();
  return { settings: snap.exists ? (snap.data().settings || {}) : {}, updatedAt: snap.data()?.updatedAt || null };
});

exports.updatePlatformConfig = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const uid = request.auth.uid;
  await requireOwner(uid);
  const settings = validateSettings(request.data?.settings);
  const ref = db.collection('platformConfig').doc(CONFIG_ID);
  const auditRef = db.collection('adminAuditLogs').doc();
  await db.runTransaction(async (tx) => {
    const currentSnap = await tx.get(ref);
    const currentSettings = currentSnap.exists && currentSnap.data().settings &&
      typeof currentSnap.data().settings === 'object'
      ? currentSnap.data().settings
      : {};
    const mergedSettings = { ...currentSettings, ...settings };
    tx.set(ref, {
      settings: mergedSettings,
      updatedAt: FieldValue.serverTimestamp(),
      updatedBy: uid
    }, { merge: true });
    tx.create(auditRef, {
      action: 'platform_config_updated',
      actorUid: uid,
      sections: Object.keys(settings),
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, updatedSections: Object.keys(settings) };
});

exports.getMyPlatformRole = onCall({ region: 'asia-south1' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
  const snap = await db.collection('platformRoles').doc(request.auth.uid).get();
  return { role: snap.exists ? String(snap.data()?.role || '') : '' };
});

const { HttpsError } = require('firebase-functions/v2/https');
const { getFirestore } = require('firebase-admin/firestore');

const db = getFirestore();

// Public IDs are Unicode-safe, normalized consistently, and kept separate
// from internal Firebase UIDs/document IDs.
function normalizePublicIdentifier(value, label = 'Public ID') {
  const id = String(value ?? '').normalize('NFC').trim();
  const points = Array.from(id);
  if (!id || points.length > 32 || /[\/\\\u0000-\u001f\u007f]/u.test(id) ||
      !/^[\p{L}\p{N}\p{M} _.-]+$/u.test(id)) {
    throw new HttpsError('invalid-argument',
      label + ' must be 1–32 Unicode letters/numbers, spaces, dots, underscores, or hyphens; slashes and control characters are not allowed.');
  }
  return id;
}

async function assertActive(uid) {
  const banSnap = await db.collection('accountBans').doc(uid).get();
  if (banSnap.data()?.active === true) {
    throw new HttpsError('permission-denied', 'This account is restricted.');
  }
}

function isActiveUserIdRegistryEntry(data) {
  return !!data && data.retired !== true && typeof data.uid === 'string' && data.uid.length > 0;
}

function validateGeneratedIdDigits(value, label = 'ID length') {
  const digits = Number(value);
  if (!Number.isInteger(digits) || digits < 3 || digits > 12) {
    throw new HttpsError('invalid-argument', label + ' must be an integer from 3 to 12.');
  }
  return digits;
}

module.exports = { normalizePublicIdentifier, assertActive, validateGeneratedIdDigits, isActiveUserIdRegistryEntry };

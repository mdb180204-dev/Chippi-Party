'use strict';

const { after, before, test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  collection,
  doc,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
} = require('firebase/firestore');

const projectId = 'demo-chippi-party-account-status';
let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId,
    firestore: { rules: fs.readFileSync('../firestore.rules', 'utf8') },
  });
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'accountBans/user-a'), { active: false, reason: '' });
    await setDoc(doc(db, 'accountBans/user-b'), { active: true, reason: 'Test restriction' });
    await setDoc(doc(db, 'platformRoles/user-a'), { role: 'User', parentUid: null });
    await setDoc(doc(db, 'platformRoles/user-b'), { role: 'Manager', parentUid: 'owner' });
  });
});

after(async () => {
  if (testEnv) await testEnv.cleanup();
});

test('signed-in users can read only their own ban and role status', async () => {
  const ownDb = testEnv.authenticatedContext('user-a').firestore();

  await assertSucceeds(getDoc(doc(ownDb, 'accountBans/user-a')));
  await assertSucceeds(getDoc(doc(ownDb, 'platformRoles/user-a')));

  await assertFails(getDoc(doc(ownDb, 'accountBans/user-b')));
  await assertFails(getDoc(doc(ownDb, 'platformRoles/user-b')));
  await assertFails(getDocs(collection(ownDb, 'platformRoles')));
  await assertFails(getDocs(collection(ownDb, 'accountBans')));
});

test('ban and role status remain client read-only', async () => {
  const db = testEnv.authenticatedContext('user-a').firestore();

  await assertFails(setDoc(doc(db, 'accountBans/user-a'), { active: true }));
  await assertFails(updateDoc(doc(db, 'accountBans/user-a'), { active: true }));
  await assertFails(deleteDoc(doc(db, 'accountBans/user-a')));

  await assertFails(setDoc(doc(db, 'platformRoles/user-a'), { role: 'Owner' }));
  await assertFails(updateDoc(doc(db, 'platformRoles/user-a'), { role: 'Owner' }));
  await assertFails(deleteDoc(doc(db, 'platformRoles/user-a')));
});

test('unauthenticated clients cannot read account status', async () => {
  const db = testEnv.unauthenticatedContext().firestore();

  await assertFails(getDoc(doc(db, 'accountBans/user-a')));
  await assertFails(getDoc(doc(db, 'platformRoles/user-a')));
});

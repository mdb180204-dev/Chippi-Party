'use strict';

const { after, before, beforeEach, test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc } = require('firebase/firestore');

const projectId = 'chippi-party-rules-test';
let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId,
    firestore: { rules: fs.readFileSync('../firestore.rules', 'utf8') },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'userIds/retired-user'), { retired: true, retiredAt: new Date() });
    await setDoc(doc(db, 'roomIds/retired-room'), { retired: true, retiredAt: new Date() });
    await setDoc(doc(db, 'platformConfig/identifierPolicy'), { userIdDigits: 7, roomIdDigits: 7 });
  });
});

after(async () => {
  if (testEnv) await testEnv.cleanup();
});

test('signed-in users can read ID policy but cannot change it', async () => {
  const db = testEnv.authenticatedContext('user-a').firestore();
  await assertSucceeds(getDoc(doc(db, 'platformConfig/identifierPolicy')));
  await assertFails(updateDoc(doc(db, 'platformConfig/identifierPolicy'), { userIdDigits: 4 }));
});

test('retired User IDs cannot be recreated or overwritten by clients', async () => {
  const db = testEnv.authenticatedContext('user-a').firestore();
  await assertFails(setDoc(doc(db, 'userIds/retired-user'), { uid: 'user-a' }));
});

test('retired Room IDs cannot be recreated or overwritten by clients', async () => {
  const db = testEnv.authenticatedContext('user-a').firestore();
  await assertFails(setDoc(doc(db, 'roomIds/retired-room'), { roomDocId: 'room-a', hostUid: 'user-a' }));
});

test('clients cannot write public ID tombstones directly', async () => {
  const db = testEnv.authenticatedContext('user-a').firestore();
  await assertFails(setDoc(doc(db, 'userIds/new-retired-id'), { retired: true, retiredAt: new Date() }));
  await assertFails(setDoc(doc(db, 'roomIds/new-retired-room'), { retired: true, retiredAt: new Date() }));
});

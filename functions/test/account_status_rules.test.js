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
    await setDoc(doc(db, 'users/user-a'), { name: 'User A', country: 'Bangladesh', gender: 'Not selected' });
    await setDoc(doc(db, 'users/user-b'), { name: 'User B', country: 'France', gender: 'Not selected' });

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


test('existing profiles can receive one unique seven-digit public User ID', async () => {
  const db = testEnv.authenticatedContext('user-a').firestore();
  const profile = doc(db, 'users/user-a');
  const registry = doc(db, 'userIds/1234567');

  await assertSucceeds((async () => {
    const { runTransaction } = require('firebase/firestore');
    await runTransaction(db, async (tx) => {
      const profileSnap = await tx.get(profile);
      const registrySnap = await tx.get(registry);
      assert.equal(profileSnap.exists(), true);
      assert.equal(registrySnap.exists(), false);
      tx.set(registry, { uid: 'user-a' });
      tx.set(profile, { userId: '1234567' }, { merge: true });
    });
  })());

  await assertSucceeds(getDoc(profile));
  await assertSucceeds(getDoc(registry));
  await assertFails(updateDoc(profile, { userId: '7654321' }));
});

test('room owners can create only unique seven-digit numeric public Room IDs', async () => {
  const db = testEnv.authenticatedContext('user-a').firestore();
  const { runTransaction } = require('firebase/firestore');
  const room = doc(db, 'audioRooms/room-doc-a');
  const registry = doc(db, 'roomIds/2345678');

  await assertSucceeds(runTransaction(db, async (tx) => {
    const existing = await tx.get(registry);
    assert.equal(existing.exists(), false);
    tx.set(room, {
      title: 'Test Room',
      category: 'Chippi Room',
      publicRoomId: '2345678',
      channelName: 'chippi_test_channel',
      hostUid: 'user-a',
      hostName: 'User A',
      seatCount: 16,
      isActive: true,
    });
    tx.set(registry, { roomDocId: 'room-doc-a' });
  }));

  await assertSucceeds(getDoc(room));
  await assertSucceeds(getDoc(registry));

  const invalidRoom = doc(db, 'audioRooms/room-doc-b');
  const invalidRegistry = doc(db, 'roomIds/CQ604t3jFkk2M4aKSFtj');
  await assertFails(runTransaction(db, async (tx) => {
    tx.set(invalidRoom, {
      title: 'Invalid Room',
      category: 'Chippi Room',
      publicRoomId: 'CQ604t3jFkk2M4aKSFtj',
      channelName: 'chippi_invalid_channel',
      hostUid: 'user-a',
      hostName: 'User A',
      seatCount: 16,
      isActive: true,
    });
    tx.set(invalidRegistry, { roomDocId: 'room-doc-b' });
  }));
});

test('existing profiles cannot claim another user ID or a non-seven-digit ID', async () => {
  const db = testEnv.authenticatedContext('user-b').firestore();

  await assertFails(updateDoc(doc(db, 'users/user-b'), { userId: '1234567' }));
  await assertFails(updateDoc(doc(db, 'users/user-b'), { userId: 'ABC1234' }));
});

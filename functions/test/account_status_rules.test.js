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
  collection, doc, getDoc, getDocs, setDoc, updateDoc, deleteDoc,
  runTransaction,
} = require('firebase/firestore');

const projectId = 'demo-chippi-party-account-status';
let testEnv;

const roomData = (hostUid = 'user-a', overrides = {}) => ({
  title: 'Test Room',
  category: 'Chippi Room',
  publicRoomId: '1234567',
  channelName: 'chippi_test_channel',
  hostUid,
  hostName: 'User A',
  seatCount: 5,
  isActive: true,
  createdAt: new Date(),
  ...overrides,
});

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
    await setDoc(doc(db, 'users/legacy-user'), { name: 'Legacy', country: 'Bangladesh', gender: 'Not selected', userId: 'OLD_ID_123' });
    await setDoc(doc(db, 'audioRooms/room-a'), roomData());
    await setDoc(doc(db, 'audioRooms/room-inactive'), roomData('user-a', { isActive: false, publicRoomId: '7654321' }));
    await setDoc(doc(db, 'audioRooms/room-a/admins/user-b'), {
      uid: 'user-b', name: 'User B', appointedBy: 'user-a', appointedAt: new Date(),
    });
    await setDoc(doc(db, 'audioRooms/room-a/seats/2'), {
      seatNumber: 2, uid: null, name: '', muted: true, locked: true,
    });
  });
});

after(async () => {
  if (testEnv) await testEnv.cleanup();
});

test('signed-in users can read only their own ban and role status', async () => {
  const db = testEnv.authenticatedContext('user-a').firestore();
  await assertSucceeds(getDoc(doc(db, 'accountBans/user-a')));
  await assertSucceeds(getDoc(doc(db, 'platformRoles/user-a')));
  await assertFails(getDoc(doc(db, 'accountBans/user-b')));
  await assertFails(getDoc(doc(db, 'platformRoles/user-b')));
  await assertFails(getDocs(collection(db, 'platformRoles')));
  await assertFails(getDocs(collection(db, 'accountBans')));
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
  await assertSucceeds(runTransaction(db, async (tx) => {
    const profileSnap = await tx.get(profile);
    const registrySnap = await tx.get(registry);
    assert.equal(profileSnap.exists(), true);
    assert.equal(registrySnap.exists(), false);
    tx.set(registry, { uid: 'user-a', createdAt: new Date() });
    tx.set(profile, { userId: '1234567', updatedAt: new Date() }, { merge: true });
  }));
  await assertSucceeds(getDoc(profile));
  await assertSucceeds(getDoc(registry));
  await assertFails(updateDoc(profile, { userId: '7654321' }));
});

test('legacy public User IDs can be registered without changing the existing ID', async () => {
  const db = testEnv.authenticatedContext('legacy-user').firestore();
  await assertSucceeds(setDoc(doc(db, 'userIds/OLD_ID_123'), {
    uid: 'legacy-user', createdAt: new Date(),
  }));
  await assertFails(setDoc(doc(db, 'userIds/OLD_ID_123'), {
    uid: 'user-a', createdAt: new Date(),
  }));
});

test('new profiles and profile edits accept the fields actually written by ProfileScreen', async () => {
  const db = testEnv.authenticatedContext('user-a').firestore();
  await assertSucceeds(updateDoc(doc(db, 'users/user-a'), {
    country: 'Saudi Arabia', signature: 'Hello', gender: 'Other',
    birthDate: null, updatedAt: new Date(),
  }));
  await assertSucceeds(updateDoc(doc(db, 'users/user-a'), {
    imageBase64: 'a'.repeat(1000), updatedAt: new Date(),
  }));
  await assertFails(updateDoc(doc(db, 'users/user-a'), { unexpectedField: true }));
});

test('room owners can create unique seven-digit Room IDs transactionally', async () => {
  const db = testEnv.authenticatedContext('user-a').firestore();
  const room = doc(db, 'audioRooms/room-new');
  const registry = doc(db, 'roomIds/2345678');
  await assertSucceeds(runTransaction(db, async (tx) => {
    assert.equal((await tx.get(registry)).exists(), false);
    tx.set(room, roomData('user-a', { publicRoomId: '2345678' }));
    tx.set(registry, { roomDocId: 'room-new', createdAt: new Date() });
  }));
  await assertSucceeds(getDoc(room));
  await assertSucceeds(getDoc(registry));

  await assertFails(setDoc(doc(db, 'roomIds/CQ604t3jFkk2M4aKSFtj'), {
    roomDocId: 'room-new', createdAt: new Date(),
  }));
});

test('room seat operations match AudioRoomService field names and permissions', async () => {
  const memberDb = testEnv.authenticatedContext('user-c').firestore();
  const ownerDb = testEnv.authenticatedContext('user-a').firestore();
  const memberSeat = doc(memberDb, 'audioRooms/room-a/seats/1');

  await assertSucceeds(setDoc(memberSeat, {
    seatNumber: 1, uid: 'user-c', name: 'User C', muted: true,
    locked: false, joinedAt: new Date(),
  }));
  await assertFails(setDoc(doc(memberDb, 'audioRooms/room-a/seats/2'), {
    seatNumber: 2, uid: 'user-c', name: 'User C', muted: true, locked: false,
  }));
  await assertSucceeds(updateDoc(doc(ownerDb, 'audioRooms/room-a/seats/1'), { muted: false }));
  await assertSucceeds(setDoc(doc(ownerDb, 'audioRooms/room-a/seats/3'), {
    seatNumber: 3, uid: null, name: '', muted: true, locked: true,
  }));
  await assertSucceeds(deleteDoc(memberSeat));
  await assertFails(setDoc(doc(memberDb, 'audioRooms/room-inactive/seats/1'), {
    seatNumber: 1, uid: 'user-c', name: 'User C', muted: true, locked: false,
  }));
});

test('room admins, kicks and messages follow owner/admin/member rules', async () => {
  const ownerDb = testEnv.authenticatedContext('user-a').firestore();
  const adminDb = testEnv.authenticatedContext('user-b').firestore();
  const memberDb = testEnv.authenticatedContext('user-c').firestore();

  await assertSucceeds(setDoc(doc(ownerDb, 'audioRooms/room-a/admins/user-d'), {
    uid: 'user-d', name: 'User D', appointedBy: 'user-a', appointedAt: new Date(),
  }));
  await assertFails(setDoc(doc(adminDb, 'audioRooms/room-a/admins/user-e'), {
    uid: 'user-e', name: 'User E', appointedBy: 'user-b', appointedAt: new Date(),
  }));
  await assertSucceeds(setDoc(doc(adminDb, 'audioRooms/room-a/kicks/user-c'), {
    uid: 'user-c', name: 'User C', duration: '1 hour', permanent: false,
    expiresAt: new Date(Date.now() + 3600000), createdBy: 'user-b', createdAt: new Date(),
  }));
  await assertFails(setDoc(doc(adminDb, 'audioRooms/room-a/kicks/user-a'), {
    uid: 'user-a', name: 'User A', duration: '1 hour', permanent: false,
    expiresAt: new Date(Date.now() + 3600000), createdBy: 'user-b', createdAt: new Date(),
  }));
  await assertFails(setDoc(doc(memberDb, 'audioRooms/room-a/kicks/user-d'), {
    uid: 'user-d', name: 'User D', duration: '1 hour', permanent: false,
    expiresAt: new Date(Date.now() + 3600000), createdBy: 'user-c', createdAt: new Date(),
  }));
  await assertSucceeds(setDoc(doc(memberDb, 'audioRooms/room-a/messages/message-1'), {
    uid: 'user-c', name: 'User C', text: 'Hello room', createdAt: new Date(),
  }));
  await assertFails(setDoc(doc(memberDb, 'audioRooms/room-inactive/messages/message-1'), {
    uid: 'user-c', name: 'User C', text: 'Hello room', createdAt: new Date(),
  }));
  await assertFails(updateDoc(doc(memberDb, 'audioRooms/room-a/messages/message-1'), { text: 'Edited' }));
});

test('existing profiles cannot claim another user ID or a malformed ID', async () => {
  const db = testEnv.authenticatedContext('user-b').firestore();
  await assertFails(updateDoc(doc(db, 'users/user-b'), { userId: '1234567' }));
  await assertFails(updateDoc(doc(db, 'users/user-b'), { userId: 'ABC1234' }));
});

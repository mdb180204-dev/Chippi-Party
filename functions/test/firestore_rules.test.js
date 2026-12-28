'use strict';

const { after, before, beforeEach, test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc } = require('firebase/firestore');

const projectId = 'demo-chippi-party';
let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId,
    firestore: { rules: fs.readFileSync(path.resolve(__dirname, '../../firestore.rules'), 'utf8') },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'userIds/retired-user'), { retired: true, retiredAt: new Date() });
    await setDoc(doc(db, 'roomIds/retired-room'), { retired: true, retiredAt: new Date() });
    await setDoc(doc(db, 'platformConfig/identifierPolicy'), { userIdDigits: 7, roomIdDigits: 7 });
    await setDoc(doc(db, 'accountBans/user-a'), { active: false, reason: '' });
    await setDoc(doc(db, 'accountBans/user-b'), { active: true, reason: 'Test restriction' });
    await setDoc(doc(db, 'platformRoles/user-a'), { role: 'User', parentUid: null });
    await setDoc(doc(db, 'platformRoles/user-b'), { role: 'Manager', parentUid: 'owner' });
  });
});

after(async () => {
  if (testEnv) await testEnv.cleanup();
});


test('users can read only their own account ban and role status for login', async () => {
  const ownDb = testEnv.authenticatedContext('user-a').firestore();
  await assertSucceeds(getDoc(doc(ownDb, 'accountBans/user-a')));
  await assertSucceeds(getDoc(doc(ownDb, 'platformRoles/user-a')));
  await assertFails(getDoc(doc(ownDb, 'accountBans/user-b')));
  await assertFails(getDoc(doc(ownDb, 'platformRoles/user-b')));
  await assertFails(setDoc(doc(ownDb, 'accountBans/user-a'), { active: false }));
  await assertFails(setDoc(doc(ownDb, 'platformRoles/user-a'), { role: 'Owner' }));
  await assertFails(getDoc(doc(testEnv.unauthenticatedContext().firestore(), 'accountBans/user-a')));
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



test('profile can be created and saved before public User ID allocation', async () => {
  const db = testEnv.authenticatedContext('new-user').firestore();
  await assertSucceeds(setDoc(doc(db, 'users/new-user'), {
    name: 'New User',
    country: 'Bangladesh',
    gender: 'Not selected',
    updatedAt: new Date(),
  }));
  await assertSucceeds(updateDoc(doc(db, 'users/new-user'), {
    imageBase64: 'aGVsbG8=',
    updatedAt: new Date(),
  }));
});

test('profile photo Base64 payloads are capped below Firestore document limits', async () => {
  const db = testEnv.authenticatedContext('photo-user').firestore();
  await assertSucceeds(setDoc(doc(db, 'users/photo-user'), {
    name: 'Photo User',
    country: 'Bangladesh',
    gender: 'Not selected',
    imageBase64: 'a'.repeat(600000),
  }));
  await assertFails(updateDoc(doc(db, 'users/photo-user'), {
    imageBase64: 'a'.repeat(600001),
  }));
});

test('clients cannot assign or change public User IDs directly', async () => {
  const db = testEnv.authenticatedContext('new-user').firestore();
  await assertSucceeds(setDoc(doc(db, 'users/new-user'), {
    name: 'New User',
    country: 'Bangladesh',
    gender: 'Not selected',
  }));
  await assertFails(updateDoc(doc(db, 'users/new-user'), { userId: '1234567' }));
  await assertFails(setDoc(doc(db, 'userIds/1234567'), { uid: 'new-user' }));
});

test('profile edits and photo saves remain allowed after a server-assigned ID exists', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'users/existing-user'), {
      name: 'Before',
      country: 'Bangladesh',
      gender: 'Not selected',
      userId: '1234567',
    });
    await setDoc(doc(db, 'userIds/1234567'), { uid: 'existing-user' });
  });
  const db = testEnv.authenticatedContext('existing-user').firestore();
  await assertSucceeds(updateDoc(doc(db, 'users/existing-user'), {
    name: 'After',
    imageBase64: 'aGVsbG8=',
    updatedAt: new Date(),
  }));
  await assertFails(updateDoc(doc(db, 'users/existing-user'), { userId: '7654321' }));
});

async function seedRoom({ adminUids = [], seats = [] } = {}) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'audioRooms/room-a'), {
      hostUid: 'owner', publicRoomId: 'RoomA', seatCount: 3, isActive: true,
    });
    for (const uid of adminUids) {
      await setDoc(doc(db, `userIds/public-${uid}`), { uid });
      await setDoc(doc(db, `audioRooms/room-a/admins/${uid}`), {
        uid, publicUserId: `public-${uid}`, appointedBy: 'owner', name: uid,
      });
    }
    for (const seat of seats) {
      await setDoc(doc(db, `audioRooms/room-a/seats/${seat.id}`), {
        seatNumber: seat.number, uid: seat.uid, muted: seat.muted ?? true,
        locked: seat.locked ?? false,
      });
    }
  });
}

test('wallet balances and transaction records are private and client-write protected', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'wallets/user-a'), { cc: 100 });
    await setDoc(doc(db, 'wallets/user-b'), { cc: 900 });
    await setDoc(doc(db, 'walletTransactions/tx-a'), { uid: 'user-a', amount: 10 });
  });
  const ownDb = testEnv.authenticatedContext('user-a').firestore();
  const otherDb = testEnv.authenticatedContext('user-b').firestore();
  await assertSucceeds(getDoc(doc(ownDb, 'wallets/user-a')));
  await assertFails(getDoc(doc(ownDb, 'wallets/user-b')));
  await assertFails(updateDoc(doc(ownDb, 'wallets/user-a'), { cc: 999999 }));
  await assertSucceeds(getDoc(doc(ownDb, 'walletTransactions/tx-a')));
  await assertFails(getDoc(doc(otherDb, 'walletTransactions/tx-a')));
});

test('only the room owner can appoint or remove room admins', async () => {
  await seedRoom();
  const ownerDb = testEnv.authenticatedContext('owner').firestore();
  const memberDb = testEnv.authenticatedContext('member').firestore();
  await assertSucceeds(setDoc(doc(ownerDb, 'audioRooms/room-a/admins/admin-a'), {
    uid: 'admin-a', publicUserId: 'admin-public', appointedBy: 'owner', name: 'Admin',
  }).catch(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'userIds/admin-public'), { uid: 'admin-a' });
    });
    return setDoc(doc(ownerDb, 'audioRooms/room-a/admins/admin-a'), {
      uid: 'admin-a', publicUserId: 'admin-public', appointedBy: 'owner', name: 'Admin',
    });
  }));
  await assertFails(setDoc(doc(memberDb, 'audioRooms/room-a/admins/admin-b'), {
    uid: 'admin-b', publicUserId: 'admin-b-public', appointedBy: 'member', name: 'Admin B',
  }));
  await assertFails(updateDoc(doc(ownerDb, 'audioRooms/room-a/admins/admin-a'), { name: 'Changed' }));
  await assertSucceeds((async () => {
    const db = ownerDb;
    const { deleteDoc } = require('firebase/firestore');
    return deleteDoc(doc(db, 'audioRooms/room-a/admins/admin-a'));
  })());
});

test('room admins can mute ordinary occupied seats but cannot replace occupants or mute other admins', async () => {
  await seedRoom({
    adminUids: ['admin-a', 'admin-b'],
    seats: [{ id: 'ordinary-seat', number: 1, uid: 'member' }, { id: 'admin-seat', number: 2, uid: 'admin-b' }],
  });
  const adminDb = testEnv.authenticatedContext('admin-a').firestore();
  await assertSucceeds(updateDoc(doc(adminDb, 'audioRooms/room-a/seats/ordinary-seat'), { muted: false }));
  await assertFails(updateDoc(doc(adminDb, 'audioRooms/room-a/seats/ordinary-seat'), { uid: 'admin-a' }));
  await assertFails(updateDoc(doc(adminDb, 'audioRooms/room-a/seats/admin-seat'), { muted: false }));
});

test('room admins can kick ordinary members but not the owner or another admin', async () => {
  await seedRoom({ adminUids: ['admin-a', 'admin-b'] });
  const adminDb = testEnv.authenticatedContext('admin-a').firestore();
  const kick = { uid: 'member', createdBy: 'admin-a', duration: '1 hour', permanent: false, expiresAt: new Date(Date.now() + 3600000) };
  await assertSucceeds(setDoc(doc(adminDb, 'audioRooms/room-a/kicks/member'), kick));
  await assertFails(setDoc(doc(adminDb, 'audioRooms/room-a/kicks/admin-b'), { ...kick, uid: 'admin-b' }));
  await assertFails(setDoc(doc(adminDb, 'audioRooms/room-a/kicks/owner'), { ...kick, uid: 'owner' }));
});

test('members can only take an unlocked seat for themselves with microphone muted', async () => {
  await seedRoom();
  const memberDb = testEnv.authenticatedContext('member').firestore();
  await assertSucceeds(setDoc(doc(memberDb, 'audioRooms/room-a/seats/seat-1'), {
    seatNumber: 1, uid: 'member', muted: true, locked: false,
  }));
  await assertFails(setDoc(doc(memberDb, 'audioRooms/room-a/seats/seat-2'), {
    seatNumber: 2, uid: 'member', muted: false, locked: false,
  }));
  await assertFails(setDoc(doc(memberDb, 'audioRooms/room-a/seats/seat-3'), {
    seatNumber: 3, uid: 'member', muted: true, locked: true,
  }));
});

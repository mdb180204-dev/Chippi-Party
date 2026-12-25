const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, Timestamp, serverTimestamp } = require('firebase/firestore');
const test = require('node:test');

const projectId = 'demo-chippi-party';
let env;

async function seedRoom() {
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'audioRooms/room-1'), {
      hostUid: 'owner',
      isActive: true,
      seatCount: 3,
      publicRoomId: 'ROOM001',
    });
    await setDoc(doc(db, 'audioRooms/room-1/seats/1'), {
      uid: null, seatNumber: 1, name: '', muted: true, locked: false,
    });
    await setDoc(doc(db, 'audioRooms/room-1/seats/2'), {
      uid: null, seatNumber: 2, name: '', muted: true, locked: true,
    });
    await setDoc(doc(db, 'audioRooms/room-1/seats/3'), {
      uid: 'other-member', seatNumber: 3, name: 'Other Member', muted: true, locked: false,
    });
    await setDoc(doc(db, 'audioRooms/room-1/admins/admin'), {
      uid: 'admin', appointedBy: 'owner',
    });
    await setDoc(doc(db, 'audioRooms/room-1/admins/other-admin'), {
      uid: 'other-admin', appointedBy: 'owner',
    });
    for (const uid of ['member', 'admin', 'other-admin']) {
      await setDoc(doc(db, `audioRooms/room-1/members/${uid}`), {
        uid, name: uid, joinedAt: Timestamp.now(),
      });
    }
  });
}

async function sendPrivateMessage(db, conversationId, messageId, message) {
  const conversationRef = doc(db, `conversations/${conversationId}`);
  const snapshot = await getDoc(conversationRef);
  const counts = snapshot.data()?.messageCounts ?? {};
  const nextCount = (counts[message.uid] ?? 0) + 1;
  const batch = writeBatch(db);
  batch.update(conversationRef, {
    messageCounts: { ...counts, [message.uid]: nextCount },
    lastMessage: message.text || 'Voice message',
    updatedAt: serverTimestamp(),
  });
  batch.set(doc(db, `conversations/${conversationId}/messages/${messageId}`), message);
  await batch.commit();
}

test.before(async () => {
  env = await initializeTestEnvironment({
    projectId,
    firestore: { rules: fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8') },
  });
});

test.after(async () => {
  if (env) await env.cleanup();
});

test('only active room entrants can read seats', async () => {
  await seedRoom();
  await assertSucceeds(getDoc(doc(env.authenticatedContext('member').firestore(), 'audioRooms/room-1/seats/1')));
  await assertFails(getDoc(doc(env.authenticatedContext('stranger').firestore(), 'audioRooms/room-1/seats/1')));
});

test('member can claim an existing vacant unlocked seat, initially muted', async () => {
  await seedRoom();
  const db = env.authenticatedContext('member').firestore();
  await assertSucceeds(updateDoc(doc(db, 'audioRooms/room-1/seats/1'), {
    uid: 'member', name: 'Member', muted: true, locked: false, joinedAt: Timestamp.now(),
  }));
});

test('member cannot claim a locked seat or occupy another user seat', async () => {
  await seedRoom();
  const db = env.authenticatedContext('member').firestore();
  await assertFails(updateDoc(doc(db, 'audioRooms/room-1/seats/2'), {
    uid: 'member', name: 'Member', muted: true, locked: false, joinedAt: Timestamp.now(),
  }));
  await assertFails(updateDoc(doc(db, 'audioRooms/room-1/seats/3'), {
    uid: 'member', name: 'Member', muted: true,
  }));
});

test('kicked member cannot read seats or claim a seat', async () => {
  await seedRoom();
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'audioRooms/room-1/kicks/member'), {
      uid: 'member', duration: 'Permanent', permanent: true, expiresAt: null,
      createdBy: 'owner', createdAt: Timestamp.now(), name: 'Member',
    });
  });
  const db = env.authenticatedContext('member').firestore();
  await assertFails(getDoc(doc(db, 'audioRooms/room-1/seats/1')));
  await assertFails(updateDoc(doc(db, 'audioRooms/room-1/seats/1'), {
    uid: 'member', name: 'Member', muted: true, locked: false, joinedAt: Timestamp.now(),
  }));
});

test('active Room Admin can mute an ordinary member but cannot remove another Admin seat', async () => {
  await seedRoom();
  const db = env.authenticatedContext('admin').firestore();
  await assertSucceeds(updateDoc(doc(db, 'audioRooms/room-1/seats/3'), { muted: false }));
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'audioRooms/room-1/seats/4'), {
      uid: 'other-admin', seatNumber: 4, name: 'Other Admin', muted: true, locked: false,
    });
  });
  await assertFails(deleteDoc(doc(db, 'audioRooms/room-1/seats/4')));
});

test('kicked Admin loses moderation access even while their Admin record remains', async () => {
  await seedRoom();
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'audioRooms/room-1/kicks/admin'), {
      uid: 'admin', duration: 'Permanent', permanent: true, expiresAt: null,
      createdBy: 'owner', createdAt: Timestamp.now(), name: 'Admin',
    });
  });
  const db = env.authenticatedContext('admin').firestore();
  await assertFails(getDoc(doc(db, 'audioRooms/room-1/seats/1')));
  await assertFails(deleteDoc(doc(db, 'audioRooms/room-1/seats/3')));
});

test('only Room Owner can lift a kick', async () => {
  await seedRoom();
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'audioRooms/room-1/kicks/member'), {
      uid: 'member', duration: '1 hour', permanent: false,
      expiresAt: Timestamp.fromMillis(Date.now() + 3600000),
      createdBy: 'owner', createdAt: Timestamp.now(), name: 'Member',
    });
  });
  const adminDb = env.authenticatedContext('admin').firestore();
  const ownerDb = env.authenticatedContext('owner').firestore();
  await assertFails(deleteDoc(doc(adminDb, 'audioRooms/room-1/kicks/member')));
  await assertSucceeds(deleteDoc(doc(ownerDb, 'audioRooms/room-1/kicks/member')));
});

test('room members can read playback state; Room Owner and active Room Admin can control it', async () => {
  await seedRoom();
  const ownerDb = env.authenticatedContext('owner').firestore();
  const adminDb = env.authenticatedContext('admin').firestore();
  const memberDb = env.authenticatedContext('member').firestore();
  const playbackPath = 'audioRooms/room-1/music/playback';
  const command = {
    source: 'youtube',
    videoId: 'abcdefghijk',
    title: '',
    publisherUid: 'owner',
    status: 'playing',
    positionMs: 0,
    volume: 100,
    updatedBy: 'owner',
    updatedAt: Timestamp.now(),
  };
  await assertSucceeds(setDoc(doc(ownerDb, playbackPath), command));
  await assertSucceeds(getDoc(doc(memberDb, playbackPath)));
  await assertSucceeds(setDoc(doc(adminDb, playbackPath), {
    ...command, updatedBy: 'admin', updatedAt: Timestamp.now(),
  }));
  await assertFails(setDoc(doc(memberDb, playbackPath), {
    ...command, updatedBy: 'member', updatedAt: serverTimestamp(),
  }));
  await assertFails(deleteDoc(doc(memberDb, playbackPath)));
});


test('conversation participants can exchange bounded voice messages; outsiders are denied', async () => {
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'conversations/private-1'), {
      participants: ['alice', 'bob'],
      participantNames: { alice: 'Alice', bob: 'Bob' },
      lastMessage: '',
      messageCounts: {},
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    });
  });
  const aliceDb = env.authenticatedContext('alice').firestore();
  const bobDb = env.authenticatedContext('bob').firestore();
  const strangerDb = env.authenticatedContext('stranger').firestore();
  const voicePath = 'conversations/private-1/messages/voice-1';
  await sendPrivateMessage(aliceDb, 'private-1', 'voice-1', {
    uid: 'alice',
    text: '',
    audioBase64: 'QUJDREVGRw==',
    audioDurationMs: 1800,
    createdAt: serverTimestamp(),
  });
  await assertSucceeds(getDoc(doc(bobDb, voicePath)));
  await assertFails(getDoc(doc(strangerDb, voicePath)));
  await assertFails(setDoc(doc(strangerDb, 'conversations/private-1/messages/voice-2'), {
    uid: 'stranger',
    text: '',
    audioBase64: 'QUJD',
    audioDurationMs: 1000,
    createdAt: serverTimestamp(),
  }));
});

test('voice messages exceeding the Firestore-safe size or duration are rejected', async () => {
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'conversations/private-2'), {
      participants: ['alice', 'bob'],
      participantNames: { alice: 'Alice', bob: 'Bob' },
      lastMessage: '',
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    });
  });
  const db = env.authenticatedContext('alice').firestore();
  const path = 'conversations/private-2/messages/too-large';
  await assertFails(sendPrivateMessage(db, 'private-2', 'too-large', {
    uid: 'alice',
    text: '',
    audioBase64: 'A'.repeat(400001),
    audioDurationMs: 1000,
    createdAt: serverTimestamp(),
  }));
  await assertFails(sendPrivateMessage(db, 'private-2', 'too-long', {
    uid: 'alice',
    text: '',
    audioBase64: 'QUJD',
    audioDurationMs: 30001,
    createdAt: serverTimestamp(),
  }));
});

test('an explicit unfollow blocks both text and voice sends until refollow', async () => {
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'conversations/unfollow-block'), {
      participants: ['alice', 'bob'],
      participantNames: { alice: 'Alice', bob: 'Bob' },
      lastMessage: '',
      messageCounts: {},
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    });
    await setDoc(doc(db, 'follows/alice/following/bob'), { uid: 'bob' });
  });
  const aliceDb = env.authenticatedContext('alice').firestore();

  // Before unfollow, the normal initial allowance applies.
  await sendPrivateMessage(aliceDb, 'unfollow-block', 'before-unfollow', {
    uid: 'alice', text: 'Hello', createdAt: serverTimestamp(),
  });

  // Trusted follow service records an explicit unfollow as a directional block.
  await env.withSecurityRulesDisabled(async (context) => {
    await deleteDoc(doc(context.firestore(), 'follows/alice/following/bob'));
    await setDoc(doc(context.firestore(), 'messageBlocks/alice/recipients/bob'), {
      senderUid: 'alice', recipientUid: 'bob', blockedAt: Timestamp.now(),
    });
  });

  await assertFails(sendPrivateMessage(aliceDb, 'unfollow-block', 'blocked-text', {
    uid: 'alice', text: 'Blocked text', createdAt: serverTimestamp(),
  }));
  await assertFails(sendPrivateMessage(aliceDb, 'unfollow-block', 'blocked-voice', {
    uid: 'alice', text: '', audioBase64: 'QUJD', audioDurationMs: 1000,
    createdAt: serverTimestamp(),
  }));

  // Following again clears the explicit block and normal eligibility resumes.
  await env.withSecurityRulesDisabled(async (context) => {
    await deleteDoc(doc(context.firestore(), 'messageBlocks/alice/recipients/bob'));
    await setDoc(doc(context.firestore(), 'follows/alice/following/bob'), { uid: 'bob' });
  });
  await sendPrivateMessage(aliceDb, 'unfollow-block', 'after-refollow', {
    uid: 'alice', text: 'Allowed after refollow', createdAt: serverTimestamp(),
  });
});

test('unfollowed recipient allows only three outgoing messages until they follow back', async () => {
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'conversations/follow-limit'), {
      participants: ['alice', 'bob'],
      participantNames: { alice: 'Alice', bob: 'Bob' },
      lastMessage: '',
      messageCounts: {},
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    });
  });
  const aliceDb = env.authenticatedContext('alice').firestore();
  const bobDb = env.authenticatedContext('bob').firestore();

  for (let i = 1; i <= 3; i++) {
    await sendPrivateMessage(aliceDb, 'follow-limit', `alice-${i}`, {
      uid: 'alice', text: `Message ${i}`, createdAt: serverTimestamp(),
    });
  }
  await assertFails(sendPrivateMessage(aliceDb, 'follow-limit', 'alice-4', {
    uid: 'alice', text: 'Fourth message', createdAt: serverTimestamp(),
  }));

  // Bob's replies have their own sender counter and do not unlock Alice.
  for (let i = 1; i <= 3; i++) {
    await sendPrivateMessage(bobDb, 'follow-limit', `bob-${i}`, {
      uid: 'bob', text: `Reply ${i}`, createdAt: serverTimestamp(),
    });
  }
  await assertFails(sendPrivateMessage(aliceDb, 'follow-limit', 'alice-still-blocked', {
    uid: 'alice', text: 'Still blocked', createdAt: serverTimestamp(),
  }));

  // Follow-back is represented by Bob following Alice.
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'follows/bob/following/alice'), {
      uid: 'alice', createdAt: Timestamp.now(),
    });
  });
  await sendPrivateMessage(aliceDb, 'follow-limit', 'alice-after-followback', {
    uid: 'alice', text: 'Now unlocked', createdAt: serverTimestamp(),
  });
  await sendPrivateMessage(aliceDb, 'follow-limit', 'alice-after-followback-2', {
    uid: 'alice', text: 'Can keep chatting', createdAt: serverTimestamp(),
  });
});



test('new user can atomically create profile and public User ID registry', async () => {
  const db = env.authenticatedContext('new-user').firestore();
  const batch = writeBatch(db);
  batch.set(doc(db, 'users/new-user'), {
    name: 'New User',
    country: 'France',
    gender: 'Not selected',
    userId: '7654321',
    updatedAt: serverTimestamp(),
  });
  batch.set(doc(db, 'userIds/7654321'), {
    uid: 'new-user',
    createdAt: serverTimestamp(),
  });
  await assertSucceeds(batch.commit());
});

test('room owner can create a room and reserve its public ID when config is absent', async () => {
  const db = env.authenticatedContext('room-owner').firestore();
  const batch = writeBatch(db);
  batch.set(doc(db, 'audioRooms/new-room'), {
    title: 'Test Room',
    category: 'Chippi Room',
    publicRoomId: '7654322',
    channelName: 'chippi_test_channel',
    hostUid: 'room-owner',
    hostName: 'Room Owner',
    seatCount: 16,
    isActive: true,
    createdAt: serverTimestamp(),
  });
  batch.set(doc(db, 'roomIds/7654322'), {
    roomDocId: 'new-room',
    createdAt: serverTimestamp(),
  });
  await assertSucceeds(batch.commit());
});

test('room creation defaults remain enabled when platform settings are partial', async () => {
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'platformConfig/global'), {
      settings: {},
    });
  });
  const db = env.authenticatedContext('room-owner-2').firestore();
  const batch = writeBatch(db);
  batch.set(doc(db, 'audioRooms/new-room-2'), {
    title: 'Partial Config Room',
    category: 'Birthday Room',
    publicRoomId: '7654323',
    channelName: 'chippi_test_channel_2',
    hostUid: 'room-owner-2',
    hostName: 'Room Owner',
    seatCount: 3,
    isActive: true,
    createdAt: serverTimestamp(),
  });
  batch.set(doc(db, 'roomIds/7654323'), {
    roomDocId: 'new-room-2',
    createdAt: serverTimestamp(),
  });
  await assertSucceeds(batch.commit());
});

const express = require("express");
const admin = require("firebase-admin");
const { RtcTokenBuilder, RtcRole } = require("agora-access-token");
const crypto = require("crypto");

const app = express();
app.use(express.json({
  limit: "32kb",
  verify: (req, res, buffer) => { req.rawBody = Buffer.from(buffer); }
}));

const APP_ID = process.env.AGORA_APP_ID;
const APP_CERTIFICATE = process.env.AGORA_APP_CERTIFICATE;
const AGORA_CUSTOMER_ID = process.env.AGORA_CUSTOMER_ID || "";
const AGORA_CUSTOMER_SECRET = process.env.AGORA_CUSTOMER_SECRET || "";
const FIREBASE_SERVICE_ACCOUNT = process.env.FIREBASE_SERVICE_ACCOUNT;
const OWNER_UID = process.env.OWNER_UID || "";

if (!admin.apps.length && FIREBASE_SERVICE_ACCOUNT) {
  admin.initializeApp({
    credential: admin.credential.cert(JSON.parse(FIREBASE_SERVICE_ACCOUNT))
  });
}

const db = () => admin.firestore();

async function requireFirebaseUser(req, res, next) {
  try {
    const authHeader = req.headers.authorization || "";
    if (!authHeader.startsWith("Bearer ")) {
      return res.status(401).json({ error: "Login required" });
    }
    if (!admin.apps.length) {
      return res.status(500).json({ error: "Firebase is not configured" });
    }
    req.user = await admin.auth().verifyIdToken(authHeader.substring(7));
    return next();
  } catch (_) {
    return res.status(401).json({ error: "Authentication failed" });
  }
}

function requireOwner(req, res, next) {
  if (!OWNER_UID) {
    return res.status(503).json({ error: "Owner security setup is required" });
  }
  if (req.user.uid !== OWNER_UID) {
    return res.status(403).json({ error: "Owner permission required" });
  }
  return next();
}

const ASSIGNABLE_ROLES = new Set([
  "Manager", "Super Admin", "Admin Leader", "Admin", "BD", "Agency", "Host"
]);

app.get("/", (req, res) => {
  res.send("Chippi Party Token Server is running");
});

app.post("/rtc-token", requireFirebaseUser, async (req, res) => {
  try {
    const { roomId, channelName } = req.body || {};

    if (
      typeof roomId !== "string" || roomId.length < 1 || roomId.length > 128 ||
      typeof channelName !== "string" ||
      !/^[a-zA-Z0-9_-]{1,64}$/.test(channelName)
    ) {
      return res.status(400).json({ error: "Invalid roomId or channelName" });
    }

    const roomRef = db().collection("audioRooms").doc(roomId);
    const [roomSnap, kickSnap] = await Promise.all([
      roomRef.get(),
      roomRef.collection("kicks").doc(req.user.uid).get()
    ]);
    if (!roomSnap.exists || roomSnap.get("isActive") !== true ||
        roomSnap.get("channelName") !== channelName) {
      return res.status(404).json({ error: "Audio room is not available" });
    }
    if (kickSnap.exists) {
      const kick = kickSnap.data();
      const isKicked = kick.permanent === true ||
        (kick.expiresAt && kick.expiresAt.toDate() > new Date());
      if (isKicked) return res.status(403).json({ error: "You are kicked from this room" });
    }

    if (!APP_ID || !APP_CERTIFICATE) {
      return res.status(500).json({ error: "Agora credentials are missing" });
    }

    const currentTime = Math.floor(Date.now() / 1000);
    const privilegeExpireTime = currentTime + 3600;
    // Allocate a stable, server-derived Agora UID; clients cannot choose or collide with another account's UID.
    const uidBytes = crypto.createHash("sha256")
      .update(`${roomId}:${req.user.uid}`)
      .digest();
    const uid = (uidBytes.readUInt32BE(0) & 0x7fffffff) || 1;
    const memberRef = roomRef.collection("members").doc(req.user.uid);
    const mappingRef = db().collection("agoraRtcSessions").doc(`${channelName}_${uid}`);
    const now = admin.firestore.Timestamp.now();
    await db().runTransaction(async (tx) => {
      const [previous, existingMapping] = await Promise.all([
        tx.get(memberRef), tx.get(mappingRef)
      ]);
      if (existingMapping.exists && existingMapping.get("userId") !== req.user.uid) {
        throw new Error("Agora UID collision; refusing to issue token");
      }
      tx.set(mappingRef, {
        roomId, userId: req.user.uid, channelName, agoraUid: uid,
        createdAt: now
      });
      tx.set(memberRef, {
        uid: req.user.uid, channelName, agoraUid: uid,
        status: "pending", joinedAt: now, lastSeenAt: now,
        lastClientSeq: previous.exists ? (previous.get("lastClientSeq") || 0) : 0,
        expiresAt: now
      }, { merge: true });
    });

    const token = RtcTokenBuilder.buildTokenWithUid(
      APP_ID,
      APP_CERTIFICATE,
      channelName,
      uid,
      RtcRole.PUBLISHER,
      privilegeExpireTime
    );

    return res.json({
      token,
      appId: APP_ID,
      channelName,
      uid,
      expiresAt: privilegeExpireTime,
      userId: req.user.uid,
      roomId,
      membershipExpiresAt: Date.now() + 90000
    });
  } catch (_) {
    return res.status(500).json({ error: "Could not create RTC token" });
  }
});

// Agora RTC event notifications are the source of truth for actual channel presence.
function isAgoraUidInChannel(channelData, uid) {
  if (!channelData || channelData.success !== true || !channelData.data ||
      channelData.data.channel_exist !== true) return false;
  const data = channelData.data;
  const users = data.mode === 1
    ? data.users
    : [...(Array.isArray(data.broadcasters) ? data.broadcasters : []),
       ...(Array.isArray(data.audience) ? data.audience : [])];
  return Array.isArray(users) && users.some((candidate) => Number(candidate) === uid);
}

async function queryAgoraChannelPresence(channelName, uid) {
  if (!AGORA_CUSTOMER_ID || !AGORA_CUSTOMER_SECRET || !APP_ID) {
    throw new Error("Agora REST API credentials are not configured");
  }
  const credential = Buffer.from(`${AGORA_CUSTOMER_ID}:${AGORA_CUSTOMER_SECRET}`).toString("base64");
  const response = await fetch(
    `https://api.agora.io/dev/v1/channel/user/${encodeURIComponent(APP_ID)}/${encodeURIComponent(channelName)}`,
    {
      method: "GET",
      headers: { Authorization: `Basic ${credential}`, Accept: "application/json" },
      signal: AbortSignal.timeout(5000)
    }
  );
  if (!response.ok) throw new Error(`Agora presence query failed: ${response.status}`);
  return isAgoraUidInChannel(await response.json(), uid);
}

function isRtcPresenceEvent(event) {
  const payload = event && event.payload || {};
  return !!event && event.productId === 1 &&
    [103, 104, 105, 106, 111, 112].includes(event.eventType) &&
    typeof payload.channelName === "string" &&
    Number.isInteger(payload.uid) && payload.uid > 0 &&
    Number.isSafeInteger(payload.clientSeq) && payload.clientSeq >= 0;
}

function validAgoraSignature(rawBody, req) {
  const secret = process.env.AGORA_WEBHOOK_SECRET || "";
  if (!secret || !rawBody) return false;
  const candidates = [
    { header: "agora-signature-v2", algorithm: "sha256" },
    { header: "agora-signature", algorithm: "sha1" }
  ];
  for (const candidate of candidates) {
    const received = req.headers[candidate.header];
    if (typeof received !== "string" || !/^[a-f0-9]+$/i.test(received)) continue;
    const expected = crypto.createHmac(candidate.algorithm, secret).update(rawBody).digest();
    const actual = Buffer.from(received, "hex");
    if (actual.length === expected.length && crypto.timingSafeEqual(actual, expected)) return true;
  }
  return false;
}

app.post("/agora/rtc-notifications", async (req, res) => {
  try {
    if (!validAgoraSignature(req.rawBody, req)) {
      return res.status(401).json({ error: "Invalid Agora signature" });
    }
    const event = req.body || {};
    const payload = event.payload || {};
    if (!isRtcPresenceEvent(event)) {
      return res.status(200).json({ success: true, ignored: true });
    }

    const mappingRef = db().collection("agoraRtcSessions")
      .doc(`${payload.channelName}_${payload.uid}`);
    const mappingSnap = await mappingRef.get();
    if (!mappingSnap.exists) return res.status(200).json({ success: true, ignored: true });
    const mapping = mappingSnap.data();
    const roomRef = db().collection("audioRooms").doc(mapping.roomId);
    const memberRef = roomRef.collection("members").doc(mapping.userId);
    const kickRef = roomRef.collection("kicks").doc(mapping.userId);

    const noticeId = typeof event.noticeId === "string" && event.noticeId.length <= 256
      ? crypto.createHash("sha256").update(event.noticeId).digest("hex")
      : null;
    const noticeRef = noticeId ? db().collection("agoraWebhookEvents").doc(noticeId) : null;
    await db().runTransaction(async (tx) => {
      const [roomSnap, memberSnap, kickSnap, noticeSnap] = await Promise.all([
        tx.get(roomRef), tx.get(memberRef), tx.get(kickRef),
        noticeRef ? tx.get(noticeRef) : Promise.resolve(null)
      ]);
      if (noticeSnap && noticeSnap.exists) return;
      if (!roomSnap.exists || !memberSnap.exists ||
          roomSnap.get("channelName") !== payload.channelName ||
          memberSnap.get("agoraUid") !== payload.uid) return;
      const lastSeq = Number(memberSnap.get("lastClientSeq") || 0);
      if (payload.clientSeq <= lastSeq) return;

      const now = admin.firestore.Timestamp.now();
      const kick = kickSnap.exists ? kickSnap.data() : null;
      const kicked = kick && (kick.permanent === true ||
        (kick.expiresAt && kick.expiresAt.toDate() > now.toDate()));
      const joining = [103, 105, 111, 112].includes(event.eventType) && roomSnap.get("isActive") === true && !kicked;
      tx.set(memberRef, {
        status: joining ? "online" : "offline",
        lastClientSeq: payload.clientSeq,
        lastSeenAt: now,
        expiresAt: joining
          ? admin.firestore.Timestamp.fromMillis(Date.now() + 90000)
          : now
      }, { merge: true });
      if (noticeRef) tx.set(noticeRef, {
        noticeIdHash: noticeId,
        roomId: mapping.roomId,
        userId: mapping.userId,
        eventType: event.eventType,
        clientSeq: payload.clientSeq,
        processedAt: now
      });
    });
    return res.status(200).json({ success: true });
  } catch (_) {
    return res.status(500).json({ error: "Could not process Agora notification" });
  }
});

// Membership records are server-managed; clients cannot forge room presence in Firestore.
app.post("/room-membership", requireFirebaseUser, async (req, res) => {
  try {
    const { roomId, channelName, action } = req.body || {};
    if (typeof roomId !== "string" || roomId.length < 1 || roomId.length > 128 ||
        typeof channelName !== "string" || !/^[a-zA-Z0-9_-]{1,64}$/.test(channelName) ||
        !["heartbeat", "leave"].includes(action)) {
      return res.status(400).json({ error: "Invalid membership request" });
    }

    const roomRef = db().collection("audioRooms").doc(roomId);
    const memberRef = roomRef.collection("members").doc(req.user.uid);
    if (action === "leave") {
      await memberRef.set({
        status: "offline",
        expiresAt: admin.firestore.Timestamp.now(),
        lastSeenAt: admin.firestore.Timestamp.now()
      }, { merge: true });
      return res.json({ success: true, membership: "left" });
    }

    const [roomSnap, kickSnap] = await Promise.all([
      roomRef.get(),
      roomRef.collection("kicks").doc(req.user.uid).get()
    ]);
    if (!roomSnap.exists || roomSnap.get("isActive") !== true ||
        roomSnap.get("channelName") !== channelName) {
      await memberRef.delete().catch(() => {});
      return res.status(404).json({ error: "Audio room is not available" });
    }
    if (kickSnap.exists) {
      const kick = kickSnap.data();
      const isKicked = kick.permanent === true ||
        (kick.expiresAt && kick.expiresAt.toDate() > new Date());
      if (isKicked) {
        await memberRef.delete().catch(() => {});
        return res.status(403).json({ error: "You are kicked from this room" });
      }
    }

    const memberSnap = await memberRef.get();
    if (!memberSnap.exists || memberSnap.get("status") !== "online" ||
        memberSnap.get("channelName") !== channelName ||
        !Number.isInteger(memberSnap.get("agoraUid"))) {
      return res.status(409).json({ error: "Agora has not confirmed that you joined this room" });
    }
    // A client heartbeat alone is never trusted: verify the UID against Agora's live roster.
    const stillInChannel = await queryAgoraChannelPresence(channelName, memberSnap.get("agoraUid"));
    if (!stillInChannel) {
      const now = admin.firestore.Timestamp.now();
      await memberRef.set({ status: "offline", expiresAt: now, lastSeenAt: now }, { merge: true });
      return res.status(409).json({ error: "Agora confirms that you are no longer in this room" });
    }
    const now = admin.firestore.Timestamp.now();
    const expiresAt = admin.firestore.Timestamp.fromMillis(Date.now() + 90000);
    await memberRef.set({ lastSeenAt: now, expiresAt }, { merge: true });
    return res.json({ success: true, membership: "active", expiresAt: expiresAt.toMillis() });
  } catch (_) {
    return res.status(500).json({ error: "Could not update room membership" });
  }
});

// Platform roles are written only by this trusted server endpoint.
// The Owner identity is pinned through the private Render OWNER_UID setting.
app.put("/owner/roles/:targetUid", requireFirebaseUser, requireOwner, async (req, res) => {
  try {
    const targetUid = req.params.targetUid;
    const role = req.body && req.body.role;

    if (!targetUid || targetUid.length > 128 || targetUid === OWNER_UID) {
      return res.status(400).json({ error: "Invalid target account" });
    }
    if (!ASSIGNABLE_ROLES.has(role)) {
      return res.status(400).json({ error: "Invalid platform role" });
    }

    const roleRef = db().collection("platformRoles").doc(targetUid);
    const auditRef = db().collection("adminAuditLogs").doc();
    const now = admin.firestore.FieldValue.serverTimestamp();

    await db().runTransaction(async (tx) => {
      tx.set(roleRef, {
        uid: targetUid,
        role,
        updatedAt: now,
        updatedBy: OWNER_UID
      });
      tx.set(auditRef, {
        action: "PLATFORM_ROLE_ASSIGNED",
        actorUid: OWNER_UID,
        targetUid,
        role,
        createdAt: now
      });
    });

    return res.json({ success: true, targetUid, role });
  } catch (_) {
    return res.status(500).json({ error: "Could not assign platform role" });
  }
});

app.delete("/owner/roles/:targetUid", requireFirebaseUser, requireOwner, async (req, res) => {
  try {
    const targetUid = req.params.targetUid;
    if (!targetUid || targetUid.length > 128 || targetUid === OWNER_UID) {
      return res.status(400).json({ error: "Invalid target account" });
    }

    const roleRef = db().collection("platformRoles").doc(targetUid);
    const auditRef = db().collection("adminAuditLogs").doc();
    const now = admin.firestore.FieldValue.serverTimestamp();

    await db().runTransaction(async (tx) => {
      const roleSnap = await tx.get(roleRef);
      if (!roleSnap.exists) {
        return;
      }
      tx.delete(roleRef);
      tx.set(auditRef, {
        action: "PLATFORM_ROLE_REMOVED",
        actorUid: OWNER_UID,
        targetUid,
        previousRole: roleSnap.get("role") || null,
        createdAt: now
      });
    });

    return res.json({ success: true, targetUid });
  } catch (_) {
    return res.status(500).json({ error: "Could not remove platform role" });
  }
});

const PORT = process.env.PORT || 3000;
if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`Chippi Party Token Server running on port ${PORT}`);
  });
}

module.exports = { app, isRtcPresenceEvent, isAgoraUidInChannel, validAgoraSignature };

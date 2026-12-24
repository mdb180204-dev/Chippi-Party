const express = require("express");
const admin = require("firebase-admin");
const { RtcTokenBuilder, RtcRole } = require("agora-access-token");

const app = express();
app.use(express.json({ limit: "32kb" }));

const APP_ID = process.env.AGORA_APP_ID;
const APP_CERTIFICATE = process.env.AGORA_APP_CERTIFICATE;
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
    const { channelName, roomId, uid } = req.body;

    if (!APP_ID || !APP_CERTIFICATE) {
      return res.status(500).json({ error: "Agora credentials are missing" });
    }

    if (
      typeof channelName !== "string" ||
      !/^[a-zA-Z0-9_-]{1,64}$/.test(channelName) ||
      !Number.isInteger(uid) ||
      uid < 1 ||
      uid > 4294967295
    ) {
      return res.status(400).json({ error: "Invalid channelName or uid" });
    }

    if (typeof roomId !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(roomId)) {
      return res.status(400).json({ error: "Invalid roomId" });
    }

    // Verify room/channel binding and active kick status on the trusted server.
    const roomRef = db().collection("audioRooms").doc(roomId);
    const [roomSnap, kickSnap] = await Promise.all([
      roomRef.get(),
      roomRef.collection("kicks").doc(req.user.uid).get()
    ]);
    if (!roomSnap.exists || roomSnap.get("isActive") !== true ||
        roomSnap.get("channelName") !== channelName) {
      return res.status(403).json({ error: "Audio room is unavailable" });
    }
    if (kickSnap.exists) {
      const kick = kickSnap.data() || {};
      const expiresAt = kick.expiresAt;
      const permanent = kick.permanent === true;
      const activeTimedKick = expiresAt && typeof expiresAt.toMillis === "function" &&
        expiresAt.toMillis() > Date.now();
      if (permanent || activeTimedKick) {
        return res.status(403).json({ error: "You are currently kicked from this room" });
      }
      await kickSnap.ref.delete();
    }

    const currentTime = Math.floor(Date.now() / 1000);
    const privilegeExpireTime = currentTime + 3600;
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
      userId: req.user.uid
    });
  } catch (_) {
    return res.status(500).json({ error: "Could not create RTC token" });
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
app.listen(PORT, () => {
  console.log(`Chippi Party Token Server running on port ${PORT}`);
});

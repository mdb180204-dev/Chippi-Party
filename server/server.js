const express = require("express");
const crypto = require("crypto");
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

// One-time Owner bootstrap. The private OWNER_UID environment value is the
// sole authority; no client-provided UID or role is trusted here.
app.post("/owner/bootstrap", requireFirebaseUser, requireOwner, async (req, res) => {
  try {
    const ownerUid = req.user.uid;
    const roleRef = db().collection("platformRoles").doc(ownerUid);
    const auditRef = db().collection("adminAuditLogs").doc();
    const now = admin.firestore.FieldValue.serverTimestamp();
    await db().runTransaction(async (tx) => {
      const existingRole = await tx.get(roleRef);
      if (existingRole.exists && existingRole.get("role") !== "Owner") {
        throw new Error("Owner role record already exists with a different role.");
      }
      if (!existingRole.exists) {
        tx.create(roleRef, {
          uid: ownerUid,
          role: "Owner",
          createdAt: now,
          updatedAt: now,
          updatedBy: ownerUid
        });
        tx.create(auditRef, {
          action: "OWNER_BOOTSTRAPPED",
          actorUid: ownerUid,
          createdAt: now
        });
      }
    });
    const ownerUser = await admin.auth().getUser(ownerUid);
    await admin.auth().setCustomUserClaims(ownerUid, {
      ...(ownerUser.customClaims || {}),
      owner: true
    });
    return res.json({ success: true, role: "Owner", claimsUpdated: true });
  } catch (_) {
    return res.status(500).json({ error: "Could not initialize Owner access" });
  }
});

app.get("/", (req, res) => {
  res.send("Chippi Party Token Server is running");
});

app.post("/rtc-token", requireFirebaseUser, async (req, res) => {
  try {
    const { roomId } = req.body || {};
    if (typeof roomId !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(roomId)) {
      return res.status(400).json({ error: "Invalid roomId" });
    }
    if (!APP_ID || !APP_CERTIFICATE) {
      return res.status(500).json({ error: "Agora credentials are missing" });
    }

    // The server is the authority for room/channel access. Never accept a
    // caller-selected channel or Agora UID.
    const roomSnap = await db().collection("audioRooms").doc(roomId).get();
    if (!roomSnap.exists || roomSnap.get("isActive") !== true) {
      return res.status(404).json({ error: "This room is no longer available" });
    }
    const channelName = roomSnap.get("channelName");
    if (typeof channelName !== "string" || !/^[a-zA-Z0-9_-]{1,64}$/.test(channelName)) {
      return res.status(409).json({ error: "Room audio channel is not configured" });
    }

    const roomRef = db().collection("audioRooms").doc(roomId);
    const kickSnap = await roomRef.collection("kicks").doc(req.user.uid).get();
    if (kickSnap.exists) {
      const kick = kickSnap.data() || {};
      const expiry = kick.expiresAt;
      const activeKick = kick.permanent === true ||
        (expiry && typeof expiry.toDate === "function" && expiry.toDate().getTime() > Date.now());
      if (activeKick) return res.status(403).json({ error: "You are kicked from this room" });
    }

    // Only a user occupying a seat with their mic explicitly enabled receives
    // publisher privileges. Everyone else receives subscriber-only access.
    const seatSnap = await roomRef.collection("seats")
      .where("uid", "==", req.user.uid).limit(1).get();
    const activeSeat = !seatSnap.empty && seatSnap.docs[0].get("muted") === false;
    const role = activeSeat ? RtcRole.PUBLISHER : RtcRole.SUBSCRIBER;

    // Stable, server-derived non-zero 32-bit Agora UID for this Firebase user.
    const uid = crypto.createHash("sha256").update(req.user.uid).digest().readUInt32BE(0) || 1;
    const privilegeExpireTime = Math.floor(Date.now() / 1000) + 300;
    const token = RtcTokenBuilder.buildTokenWithUid(
      APP_ID, APP_CERTIFICATE, channelName, uid, role, privilegeExpireTime
    );

    return res.json({
      token, appId: APP_ID, channelName, uid,
      role: activeSeat ? "publisher" : "subscriber",
      expiresAt: privilegeExpireTime, userId: req.user.uid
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

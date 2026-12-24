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
    const { channelName, uid } = req.body;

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


const MAX_CC_OPERATION = 10000000;
const ALLOWED_TREASURY_RECIPIENT_ROLES = new Set(["Manager", "Super Admin"]);

function validateCcAmount(value) {
  const amount = Number(value);
  return Number.isSafeInteger(amount) && amount > 0 && amount <= MAX_CC_OPERATION
    ? amount : null;
}

// Only the configured Owner can create new CC in the platform treasury.
// This records every mint with a reason and an immutable audit entry.
app.post("/owner/cc/mint", requireFirebaseUser, requireOwner, async (req, res) => {
  try {
    const amount = validateCcAmount(req.body && req.body.amount);
    const reason = String((req.body && req.body.reason) || "").trim();
    if (!amount || reason.length < 5 || reason.length > 200) {
      return res.status(400).json({ error: "Enter a valid amount and a 5-200 character reason." });
    }

    const treasuryRef = db().collection("platformTreasury").doc("cc");
    const auditRef = db().collection("adminAuditLogs").doc();
    const now = admin.firestore.FieldValue.serverTimestamp();
    let newBalance = 0;

    await db().runTransaction(async (tx) => {
      const treasurySnap = await tx.get(treasuryRef);
      const current = treasurySnap.exists ? Number(treasurySnap.get("ccBalance") || 0) : 0;
      if (!Number.isSafeInteger(current) || current < 0 || current + amount > Number.MAX_SAFE_INTEGER) {
        throw new Error("Treasury balance is invalid or has reached its safe limit.");
      }
      newBalance = current + amount;
      tx.set(treasuryRef, {
        currency: "CC",
        ccBalance: newBalance,
        updatedAt: now,
        updatedBy: OWNER_UID
      }, { merge: true });
      tx.create(auditRef, {
        action: "CC_TREASURY_MINT",
        actorUid: OWNER_UID,
        amountCC: amount,
        balanceAfter: newBalance,
        reason,
        createdAt: now
      });
    });

    return res.json({ success: true, mintedCC: amount, treasuryBalance: newBalance });
  } catch (_) {
    return res.status(500).json({ error: "Could not mint CC to treasury." });
  }
});

// Treasury releases are restricted to Manager and Super Admin accounts.
// Downstream distribution to Sellers and Users is handled by their parent roles.
app.post("/owner/cc/issue", requireFirebaseUser, requireOwner, async (req, res) => {
  try {
    const targetUid = String((req.body && req.body.targetUid) || "").trim();
    const amount = validateCcAmount(req.body && req.body.amount);
    const reason = String((req.body && req.body.reason) || "").trim();
    if (!targetUid || targetUid.length > 128 || targetUid === OWNER_UID ||
        !amount || reason.length < 5 || reason.length > 200) {
      return res.status(400).json({ error: "Enter a valid Manager/Super Admin UID, amount, and reason." });
    }

    const roleRef = db().collection("platformRoles").doc(targetUid);
    const walletRef = db().collection("wallets").doc(targetUid);
    const treasuryRef = db().collection("platformTreasury").doc("cc");
    const auditRef = db().collection("adminAuditLogs").doc();
    const ledgerRef = db().collection("walletTransactions").doc();
    const now = admin.firestore.FieldValue.serverTimestamp();
    let treasuryAfter = 0;
    let recipientAfter = 0;

    await db().runTransaction(async (tx) => {
      const [roleSnap, treasurySnap, walletSnap] = await Promise.all([
        tx.get(roleRef), tx.get(treasuryRef), tx.get(walletRef)
      ]);
      const role = String(roleSnap.data()?.role || "");
      if (!ALLOWED_TREASURY_RECIPIENT_ROLES.has(role)) {
        const error = new Error("CC can be issued from treasury only to a Manager or Super Admin.");
        error.statusCode = 403;
        throw error;
      }
      const treasuryBalance = Number(treasurySnap.data()?.ccBalance || 0);
      const wallet = walletSnap.data() || {};
      const walletBalance = Number(wallet.ccBalance || 0);
      if (!Number.isSafeInteger(treasuryBalance) || treasuryBalance < amount) {
        const error = new Error("Insufficient CC in platform treasury.");
        error.statusCode = 409;
        throw error;
      }
      if (!Number.isSafeInteger(walletBalance) || walletBalance < 0 ||
          walletBalance + amount > Number.MAX_SAFE_INTEGER) {
        throw new Error("Recipient wallet balance is invalid or has reached its safe limit.");
      }
      treasuryAfter = treasuryBalance - amount;
      recipientAfter = walletBalance + amount;
      tx.set(treasuryRef, { currency: "CC", ccBalance: treasuryAfter, updatedAt: now, updatedBy: OWNER_UID }, { merge: true });
      tx.set(walletRef, { ccBalance: recipientAfter, updatedAt: now }, { merge: true });
      tx.create(ledgerRef, {
        type: "owner_treasury_cc_received",
        uid: targetUid,
        counterpartyUid: OWNER_UID,
        amountCC: amount,
        createdAt: now
      });
      tx.create(auditRef, {
        action: "CC_TREASURY_ISSUE",
        actorUid: OWNER_UID,
        targetUid,
        targetRole: role,
        amountCC: amount,
        treasuryBalanceAfter: treasuryAfter,
        recipientBalanceAfter: recipientAfter,
        reason,
        createdAt: now
      });
    });

    return res.json({ success: true, targetUid, issuedCC: amount, treasuryBalance: treasuryAfter, recipientBalance: recipientAfter });
  } catch (error) {
    const status = Number(error && error.statusCode) || 500;
    return res.status(status).json({ error: status === 500 ? "Could not issue CC from treasury." : error.message });
  }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`Chippi Party Token Server running on port ${PORT}`);
});

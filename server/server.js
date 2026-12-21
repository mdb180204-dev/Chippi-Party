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
  "Manager", "Super Admin", "Admin Leader", "Admin", "BD", "Agency", "Host", "Seller"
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


const MAX_RECHARGE_CC = 10000000;

// Owner-only queue for reviewing the latest recharge submissions.
// The endpoint exposes only the fields needed to verify and process a request.
app.get("/owner/recharge/pending", requireFirebaseUser, requireOwner, async (req, res) => {
  try {
    const snapshot = await db().collection("rechargeRequests")
      .orderBy("createdAt", "desc")
      .limit(200)
      .get();
    const requests = snapshot.docs
      .filter((doc) => doc.get("status") === "pending")
      .slice(0, 100)
      .map((doc) => {
        const data = doc.data();
        const createdAt = data.createdAt && typeof data.createdAt.toDate === "function"
          ? data.createdAt.toDate().toISOString()
          : null;
        return {
          requestId: doc.id,
          buyerUid: data.uid || null,
          sellerUid: data.sellerUid || null,
          amountCC: Number(data.amountCC) || 0,
          paymentReference: data.paymentReference || "",
          createdAt
        };
      });
    return res.json({ success: true, requests, scanned: snapshot.size });
  } catch (_) {
    return res.status(500).json({ error: "Could not load pending recharge requests." });
  }
});

// A recharge request never credits a wallet. CC is credited only after the
// Owner independently verifies the payment and approves the request.
app.post("/recharge/request", requireFirebaseUser, async (req, res) => {
  try {
    const amountCC = Number(req.body && req.body.amountCC);
    const sellerUid = String((req.body && req.body.sellerUid) || "").trim();
    const paymentReference = String((req.body && req.body.paymentReference) || "").trim();
    if (!Number.isSafeInteger(amountCC) || amountCC < 1 || amountCC > MAX_RECHARGE_CC ||
        !sellerUid || sellerUid.length > 128 || sellerUid === req.user.uid ||
        paymentReference.length < 4 || paymentReference.length > 120) {
      return res.status(400).json({ error: "Invalid recharge amount, Seller account, or payment reference." });
    }

    const sellerRoleRef = db().collection("platformRoles").doc(sellerUid);
    const sellerRole = await sellerRoleRef.get();
    if (!sellerRole.exists || sellerRole.get("role") !== "Seller") {
      return res.status(400).json({ error: "Selected account is not an active Seller." });
    }

    const requestRef = db().collection("rechargeRequests").doc();
    await requestRef.create({
      uid: req.user.uid,
      sellerUid,
      amountCC,
      paymentReference,
      status: "pending",
      managerCommissionRateBps: 400,
      superAdminCommissionRateBps: 200,
      commissionStatus: "pending_currency_configuration",
      createdAt: admin.firestore.FieldValue.serverTimestamp()
    });
    return res.status(201).json({ success: true, rechargeRequestId: requestRef.id, status: "pending" });
  } catch (_) {
    return res.status(500).json({ error: "Could not create recharge request." });
  }
});

// Owner confirms payment outside the app before this endpoint is called.
// Commission percentages are stored, but payout is deliberately not guessed
// until the commission currency and settlement rules are configured.
app.post("/owner/recharge/:requestId/approve", requireFirebaseUser, requireOwner, async (req, res) => {
  try {
    const requestId = String(req.params.requestId || "");
    if (!/^[A-Za-z0-9_-]{1,128}$/.test(requestId)) {
      return res.status(400).json({ error: "Invalid recharge request ID." });
    }
    const requestRef = db().collection("rechargeRequests").doc(requestId);
    const auditRef = db().collection("adminAuditLogs").doc();
    const requestSnap = await requestRef.get();
    if (!requestSnap.exists) return res.status(404).json({ error: "Recharge request not found." });
    const recharge = requestSnap.data() || {};
    if (recharge.status !== "pending") return res.status(409).json({ error: "Recharge request is not pending." });

    const buyerUid = recharge.uid;
    const amountCC = Number(recharge.amountCC);
    if (typeof buyerUid !== "string" || !Number.isSafeInteger(amountCC) ||
        amountCC < 1 || amountCC > MAX_RECHARGE_CC) {
      return res.status(409).json({ error: "Recharge request data is invalid." });
    }

    const walletRef = db().collection("wallets").doc(buyerUid);
    const ledgerRef = db().collection("walletTransactions").doc();
    let balanceAfter = 0;
    await db().runTransaction(async (tx) => {
      const [freshRequest, walletSnap] = await Promise.all([
        tx.get(requestRef), tx.get(walletRef)
      ]);
      if (!freshRequest.exists || freshRequest.get("status") !== "pending") {
        const error = new Error("Recharge request was already processed.");
        error.statusCode = 409;
        throw error;
      }
      const wallet = walletSnap.data() || {};
      const currentCC = Number(wallet.ccBalance || 0);
      if (!Number.isSafeInteger(currentCC) || currentCC < 0 ||
          currentCC + amountCC > Number.MAX_SAFE_INTEGER) {
        throw new Error("Wallet balance is invalid or has reached its safe limit.");
      }
      balanceAfter = currentCC + amountCC;
      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.set(walletRef, { ccBalance: balanceAfter, updatedAt: now }, { merge: true });
      tx.update(requestRef, {
        status: "approved",
        approvedBy: OWNER_UID,
        approvedAt: now,
        commissionStatus: "pending_currency_configuration"
      });
      tx.create(ledgerRef, {
        type: "recharge_approved",
        uid: buyerUid,
        amountCC,
        referenceId: requestId,
        createdAt: now
      });
      tx.create(auditRef, {
        action: "RECHARGE_APPROVED",
        actorUid: OWNER_UID,
        targetUid: buyerUid,
        rechargeRequestId: requestId,
        amountCC,
        balanceAfter,
        managerCommissionRateBps: 400,
        superAdminCommissionRateBps: 200,
        commissionStatus: "pending_currency_configuration",
        createdAt: now
      });
    });
    return res.json({
      success: true,
      rechargeRequestId: requestId,
      creditedCC: amountCC,
      buyerBalance: balanceAfter,
      commissionStatus: "pending_currency_configuration"
    });
  } catch (error) {
    const status = Number(error && error.statusCode) || 500;
    return res.status(status).json({ error: status === 500 ? "Could not approve recharge." : error.message });
  }
});

app.post("/owner/recharge/:requestId/reject", requireFirebaseUser, requireOwner, async (req, res) => {
  try {
    const requestId = String(req.params.requestId || "");
    const reason = String((req.body && req.body.reason) || "").trim();
    if (!/^[A-Za-z0-9_-]{1,128}$/.test(requestId) || reason.length < 5 || reason.length > 200) {
      return res.status(400).json({ error: "Invalid request ID or rejection reason." });
    }
    const requestRef = db().collection("rechargeRequests").doc(requestId);
    const auditRef = db().collection("adminAuditLogs").doc();
    await db().runTransaction(async (tx) => {
      const snap = await tx.get(requestRef);
      if (!snap.exists || snap.get("status") !== "pending") {
        const error = new Error("Recharge request not found or already processed.");
        error.statusCode = 409;
        throw error;
      }
      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.update(requestRef, { status: "rejected", rejectedBy: OWNER_UID, rejectedAt: now, rejectionReason: reason });
      tx.create(auditRef, {
        action: "RECHARGE_REJECTED",
        actorUid: OWNER_UID,
        rechargeRequestId: requestId,
        targetUid: snap.get("uid"),
        reason,
        createdAt: now
      });
    });
    return res.json({ success: true, rechargeRequestId: requestId, status: "rejected" });
  } catch (error) {
    const status = Number(error && error.statusCode) || 500;
    return res.status(status).json({ error: status === 500 ? "Could not reject recharge." : error.message });
  }
});




app.post("/distribution/seller/cc/issue", requireFirebaseUser, async (req, res) => {
  try {
    const senderUid = req.user.uid;
    const sellerPublicId = String((req.body && req.body.sellerUserId) || "").trim();
    const amountCC = Number(req.body && req.body.amountCC);
    if (!/^[A-Za-z0-9_-]{1,32}$/.test(sellerPublicId) ||
        !Number.isSafeInteger(amountCC) || amountCC < 1 || amountCC > MAX_RECHARGE_CC) {
      return res.status(400).json({ error: "Enter a valid Seller User ID and CC amount." });
    }

    const senderRoleRef = db().collection("platformRoles").doc(senderUid);
    const sellerIdRef = db().collection("userIds").doc(sellerPublicId);
    const senderWalletRef = db().collection("wallets").doc(senderUid);
    const auditRef = db().collection("adminAuditLogs").doc();
    const ledgerRef = db().collection("walletTransactions").doc();
    let senderRole = "";
    let senderBalanceAfter = 0;
    let sellerBalanceAfter = 0;
    let sellerUid = "";

    await db().runTransaction(async (tx) => {
      const [senderRoleSnap, sellerIdSnap] = await Promise.all([
        tx.get(senderRoleRef), tx.get(sellerIdRef)
      ]);
      senderRole = String(senderRoleSnap.data()?.role || "");
      if (!["Manager", "Super Admin"].includes(senderRole)) {
        const error = new Error("Only a Manager or Super Admin can issue Seller CC stock.");
        error.statusCode = 403;
        throw error;
      }
      if (!sellerIdSnap.exists || typeof sellerIdSnap.get("uid") !== "string") {
        const error = new Error("Seller User ID was not found.");
        error.statusCode = 404;
        throw error;
      }
      sellerUid = sellerIdSnap.get("uid");
      if (sellerUid === senderUid) {
        const error = new Error("You cannot issue Seller stock to your own account.");
        error.statusCode = 400;
        throw error;
      }

      const sellerRoleRef = db().collection("platformRoles").doc(sellerUid);
      const sellerWalletRef = db().collection("wallets").doc(sellerUid);
      const [sellerRoleSnap, senderWalletSnap, sellerWalletSnap] = await Promise.all([
        tx.get(sellerRoleRef), tx.get(senderWalletRef), tx.get(sellerWalletRef)
      ]);
      if (!sellerRoleSnap.exists || sellerRoleSnap.get("role") !== "Seller") {
        const error = new Error("Selected account is not an active Seller.");
        error.statusCode = 400;
        throw error;
      }

      const senderBalance = Number(senderWalletSnap.data()?.ccBalance || 0);
      const sellerBalance = Number(sellerWalletSnap.data()?.ccBalance || 0);
      if (!Number.isSafeInteger(senderBalance) || senderBalance < amountCC) {
        const error = new Error("Insufficient CC in your wallet to issue Seller stock.");
        error.statusCode = 409;
        throw error;
      }
      if (!Number.isSafeInteger(sellerBalance) || sellerBalance < 0 ||
          sellerBalance + amountCC > Number.MAX_SAFE_INTEGER) {
        const error = new Error("Seller wallet balance is invalid.");
        error.statusCode = 409;
        throw error;
      }

      senderBalanceAfter = senderBalance - amountCC;
      sellerBalanceAfter = sellerBalance + amountCC;
      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.set(senderWalletRef, { ccBalance: senderBalanceAfter, updatedAt: now }, { merge: true });
      tx.set(sellerWalletRef, { ccBalance: sellerBalanceAfter, updatedAt: now }, { merge: true });
      tx.create(ledgerRef, {
        type: "seller_cc_stock_received",
        uid: sellerUid,
        counterpartyUid: senderUid,
        amountCC,
        senderRole,
        createdAt: now
      });
      tx.create(auditRef, {
        action: "SELLER_CC_STOCK_ISSUED",
        actorUid: senderUid,
        actorRole: senderRole,
        targetUid: sellerUid,
        sellerPublicId,
        amountCC,
        senderBalanceAfter,
        sellerBalanceAfter,
        createdAt: now
      });
    });

    return res.json({
      success: true,
      sellerUserId: sellerPublicId,
      issuedCC: amountCC,
      senderBalance: senderBalanceAfter,
      sellerStock: sellerBalanceAfter
    });
  } catch (error) {
    const status = Number(error && error.statusCode) || 500;
    return res.status(status).json({
      error: status === 500 ? "Could not issue CC stock to Seller." : error.message
    });
  }
});

app.get("/seller/recharge/me", requireFirebaseUser, async (req, res) => {
  try {
    const uid = req.user.uid;
    const [roleSnap, walletSnap] = await Promise.all([
      db().collection("platformRoles").doc(uid).get(),
      db().collection("wallets").doc(uid).get()
    ]);
    const isSeller = roleSnap.exists && roleSnap.get("role") === "Seller";
    const stock = Number(walletSnap.data()?.ccBalance || 0);
    if (!Number.isSafeInteger(stock) || stock < 0) {
      return res.status(409).json({ error: "Seller CC stock is invalid." });
    }
    return res.json({ isSeller, ccStock: isSeller ? stock : 0 });
  } catch (_) {
    return res.status(500).json({ error: "Could not load Seller recharge access." });
  }
});

// Seller-to-user CC recharge. Seller confirms receipt of the user's direct payment
// outside the app, then transfers CC from the Seller's own wallet inventory.
// The transfer is atomic: the Seller is debited and the buyer is credited once.
app.post("/seller/recharge/issue", requireFirebaseUser, async (req, res) => {
  try {
    const amountCC = Number(req.body && req.body.amountCC);
    const publicUserId = String((req.body && req.body.userId) || "").trim();
    if (!Number.isSafeInteger(amountCC) || amountCC < 1 || amountCC > MAX_RECHARGE_CC ||
        !/^[A-Za-z0-9_-]{1,32}$/.test(publicUserId)) {
      return res.status(400).json({ error: "Enter a valid User ID and CC amount." });
    }

    const sellerUid = req.user.uid;
    const roleRef = db().collection("platformRoles").doc(sellerUid);
    const idRef = db().collection("userIds").doc(publicUserId);
    const sellerWalletRef = db().collection("wallets").doc(sellerUid);
    const ledgerRef = db().collection("walletTransactions").doc();
    const auditRef = db().collection("adminAuditLogs").doc();
    let sellerBalanceAfter = 0;
    let buyerBalanceAfter = 0;
    let buyerUid = "";

    await db().runTransaction(async (tx) => {
      const [roleSnap, idSnap] = await Promise.all([tx.get(roleRef), tx.get(idRef)]);
      if (!roleSnap.exists || roleSnap.get("role") !== "Seller") {
        const error = new Error("Only an active Seller can issue direct CC recharge.");
        error.statusCode = 403;
        throw error;
      }
      if (!idSnap.exists || typeof idSnap.get("uid") !== "string") {
        const error = new Error("User ID was not found.");
        error.statusCode = 404;
        throw error;
      }
      buyerUid = idSnap.get("uid");
      if (buyerUid === sellerUid) {
        const error = new Error("Seller cannot recharge their own account.");
        error.statusCode = 400;
        throw error;
      }

      const buyerWalletRef = db().collection("wallets").doc(buyerUid);
      const [sellerWalletSnap, buyerWalletSnap] = await Promise.all([
        tx.get(sellerWalletRef), tx.get(buyerWalletRef)
      ]);
      const sellerWallet = sellerWalletSnap.data() || {};
      const buyerWallet = buyerWalletSnap.data() || {};
      const sellerBalance = Number(sellerWallet.ccBalance || 0);
      const buyerBalance = Number(buyerWallet.ccBalance || 0);
      if (!Number.isSafeInteger(sellerBalance) || sellerBalance < amountCC) {
        const error = new Error("Insufficient Seller CC stock.");
        error.statusCode = 409;
        throw error;
      }
      if (!Number.isSafeInteger(buyerBalance) || buyerBalance < 0 ||
          buyerBalance + amountCC > Number.MAX_SAFE_INTEGER) {
        const error = new Error("Buyer wallet balance is invalid.");
        error.statusCode = 409;
        throw error;
      }

      sellerBalanceAfter = sellerBalance - amountCC;
      buyerBalanceAfter = buyerBalance + amountCC;
      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.set(sellerWalletRef, { ccBalance: sellerBalanceAfter, updatedAt: now }, { merge: true });
      tx.set(buyerWalletRef, { ccBalance: buyerBalanceAfter, updatedAt: now }, { merge: true });
      tx.create(ledgerRef, {
        type: "seller_direct_recharge",
        uid: buyerUid,
        amountCC,
        sellerUid,
        publicUserId,
        // Balance snapshots allow a conservative reversal: no later wallet
        // movement may have occurred before the original credit is reclaimed.
        sellerBalanceAfter,
        buyerBalanceAfter,
        createdAt: now
      });
      tx.create(auditRef, {
        action: "SELLER_DIRECT_CC_RECHARGE",
        actorUid: sellerUid,
        targetUid: buyerUid,
        publicUserId,
        amountCC,
        sellerBalanceAfter,
        buyerBalanceAfter,
        createdAt: now
      });
    });

    return res.json({
      success: true,
      creditedCC: amountCC,
      userId: publicUserId,
      buyerBalance: buyerBalanceAfter,
      sellerStock: sellerBalanceAfter
    });
  } catch (error) {
    const status = Number(error && error.statusCode) || 500;
    return res.status(status).json({
      error: status === 500 ? "Could not complete Seller CC recharge." : error.message
    });
  }
});


// Owner-only reversal for an erroneous Seller direct recharge.
// Reversal is all-or-nothing: if any of the credited CC has been spent,
// the operation is rejected rather than creating a negative wallet balance.

// Owner-only list of recent Seller direct recharge ledger entries.
app.get("/owner/cc/seller-recharges", requireFirebaseUser, requireOwner, async (req, res) => {
  try {
    const snapshot = await db().collection("walletTransactions")
      .where("type", "==", "seller_direct_recharge")
      .limit(100)
      .get();
    const transactions = snapshot.docs.map((doc) => {
      const data = doc.data() || {};
      const createdAt = data.createdAt && typeof data.createdAt.toDate === "function"
        ? data.createdAt.toDate().toISOString()
        : null;
      return {
        transactionId: doc.id,
        userId: String(data.publicUserId || ""),
        buyerUid: String(data.uid || ""),
        sellerUid: String(data.sellerUid || ""),
        amountCC: Number(data.amountCC) || 0,
        createdAt,
        reversed: Boolean(data.reversedAt || data.reversedBy || data.reversalTransactionId)
      };
    }).sort((a, b) => String(b.createdAt || "").localeCompare(String(a.createdAt || "")));
    return res.json({ success: true, transactions });
  } catch (_) {
    return res.status(500).json({ error: "Could not load Seller recharge history." });
  }
});

app.post("/owner/cc/reverse-seller-recharge", requireFirebaseUser, requireOwner, async (req, res) => {
  try {
    const transactionId = String((req.body && req.body.transactionId) || "").trim();
    const reason = String((req.body && req.body.reason) || "").trim();
    if (!/^[A-Za-z0-9_-]{1,128}$/.test(transactionId) || reason.length < 5 || reason.length > 300) {
      return res.status(400).json({ error: "Provide a valid transaction ID and a reason of 5–300 characters." });
    }

    const originalRef = db().collection("walletTransactions").doc(transactionId);
    const reversalRef = db().collection("walletTransactions").doc();
    const auditRef = db().collection("adminAuditLogs").doc();
    let buyerUid = "";
    let sellerUid = "";
    let amountCC = 0;
    let buyerBalanceAfter = 0;
    let sellerBalanceAfter = 0;

    await db().runTransaction(async (tx) => {
      const originalSnap = await tx.get(originalRef);
      if (!originalSnap.exists) {
        const error = new Error("Original transaction was not found.");
        error.statusCode = 404;
        throw error;
      }
      const original = originalSnap.data() || {};
      if (original.type !== "seller_direct_recharge") {
        const error = new Error("Only Seller direct recharge transactions can be reversed here.");
        error.statusCode = 409;
        throw error;
      }
      if (original.reversedAt || original.reversedBy || original.reversalTransactionId) {
        const error = new Error("This transaction has already been reversed.");
        error.statusCode = 409;
        throw error;
      }

      buyerUid = String(original.uid || "");
      sellerUid = String(original.sellerUid || "");
      amountCC = Number(original.amountCC);
      if (!buyerUid || !sellerUid || buyerUid === sellerUid ||
          !Number.isSafeInteger(amountCC) || amountCC < 1 || amountCC > MAX_RECHARGE_CC) {
        const error = new Error("Original transaction data is invalid.");
        error.statusCode = 409;
        throw error;
      }

      const buyerWalletRef = db().collection("wallets").doc(buyerUid);
      const sellerWalletRef = db().collection("wallets").doc(sellerUid);
      const [buyerWalletSnap, sellerWalletSnap] = await Promise.all([
        tx.get(buyerWalletRef), tx.get(sellerWalletRef)
      ]);
      const buyerBalance = Number(buyerWalletSnap.data()?.ccBalance || 0);
      const sellerBalance = Number(sellerWalletSnap.data()?.ccBalance || 0);
      const originalBuyerBalanceAfter = Number(original.buyerBalanceAfter);
      if (!Number.isSafeInteger(buyerBalance) || !Number.isSafeInteger(originalBuyerBalanceAfter) ||
          buyerBalance !== originalBuyerBalanceAfter || buyerBalance < amountCC) {
        const error = new Error("The recipient wallet changed after this recharge, or this older transaction has no balance snapshot. For safety, no balance was changed.");
        error.statusCode = 409;
        throw error;
      }
      if (!Number.isSafeInteger(sellerBalance) || sellerBalance < 0 ||
          sellerBalance + amountCC > Number.MAX_SAFE_INTEGER) {
        const error = new Error("Seller wallet balance is invalid.");
        error.statusCode = 409;
        throw error;
      }

      buyerBalanceAfter = buyerBalance - amountCC;
      sellerBalanceAfter = sellerBalance + amountCC;
      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.set(buyerWalletRef, { ccBalance: buyerBalanceAfter, updatedAt: now }, { merge: true });
      tx.set(sellerWalletRef, { ccBalance: sellerBalanceAfter, updatedAt: now }, { merge: true });
      tx.update(originalRef, {
        reversedAt: now,
        reversedBy: OWNER_UID,
        reversalReason: reason,
        reversalTransactionId: reversalRef.id
      });
      tx.create(reversalRef, {
        type: "owner_seller_recharge_reversal",
        uid: sellerUid,
        counterpartyUid: buyerUid,
        amountCC,
        originalTransactionId: transactionId,
        reason,
        actorUid: OWNER_UID,
        createdAt: now
      });
      tx.create(auditRef, {
        action: "OWNER_SELLER_RECHARGE_REVERSED",
        actorUid: OWNER_UID,
        originalTransactionId: transactionId,
        reversalTransactionId: reversalRef.id,
        targetUid: buyerUid,
        sellerUid,
        amountCC,
        buyerBalanceAfter,
        sellerBalanceAfter,
        reason,
        createdAt: now
      });
    });

    return res.json({
      success: true,
      originalTransactionId: transactionId,
      reversalTransactionId: reversalRef.id,
      reversedCC: amountCC,
      buyerBalance: buyerBalanceAfter,
      sellerBalance: sellerBalanceAfter
    });
  } catch (error) {
    const status = Number(error && error.statusCode) || 500;
    return res.status(status).json({
      error: status === 500 ? "Could not reverse Seller recharge." : error.message
    });
  }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`Chippi Party Token Server running on port ${PORT}`);
});

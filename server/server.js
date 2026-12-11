
const express = require("express");
const admin = require("firebase-admin");
const { RtcTokenBuilder, RtcRole } = require("agora-access-token");

const app = express();
app.use(express.json());

const APP_ID = process.env.AGORA_APP_ID;
const APP_CERTIFICATE = process.env.AGORA_APP_CERTIFICATE;
const FIREBASE_SERVICE_ACCOUNT = process.env.FIREBASE_SERVICE_ACCOUNT;

if (!admin.apps.length && FIREBASE_SERVICE_ACCOUNT) {
  admin.initializeApp({
    credential: admin.credential.cert(
      JSON.parse(FIREBASE_SERVICE_ACCOUNT)
    )
  });
}

app.get("/", (req, res) => {
  res.send("Chippi Party Token Server is running");
});

app.post("/rtc-token", async (req, res) => {
  try {
    const authHeader = req.headers.authorization || "";

    if (!authHeader.startsWith("Bearer ")) {
      return res.status(401).json({ error: "Login required" });
    }

    if (!admin.apps.length) {
      return res.status(500).json({ error: "Firebase is not configured" });
    }

    const idToken = authHeader.substring(7);
    const decodedToken = await admin.auth().verifyIdToken(idToken);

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
    const expireTime = 3600;
    const privilegeExpireTime = currentTime + expireTime;

    const token = RtcTokenBuilder.buildTokenWithUid(
      APP_ID,
      APP_CERTIFICATE,
      channelName,
      uid,
      RtcRole.PUBLISHER,
      privilegeExpireTime
    );

    res.json({
      token,
      appId: APP_ID,
      channelName,
      uid,
      expiresAt: privilegeExpireTime,
      userId: decodedToken.uid
    });
  } catch (error) {
    return res.status(401).json({ error: "Authentication failed" });
  }
});

const PORT = process.env.PORT || 3000;

app.listen(PORT, () => {
  console.log(`Chippi Party Token Server running on port ${PORT}`);
});

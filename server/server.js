
const express = require("express");
const { RtcTokenBuilder, RtcRole } = require("agora-access-token");

const app = express();
app.use(express.json());

const APP_ID = process.env.AGORA_APP_ID;
const APP_CERTIFICATE = process.env.AGORA_APP_CERTIFICATE;

app.get("/", (req, res) => {
  res.send("Chippi Party Token Server is running");
});

app.post("/rtc-token", (req, res) => {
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

  const role = RtcRole.PUBLISHER;
  const expireTime = 3600;
  const currentTime = Math.floor(Date.now() / 1000);
  const privilegeExpireTime = currentTime + expireTime;

  const token = RtcTokenBuilder.buildTokenWithUid(
    APP_ID,
    APP_CERTIFICATE,
    channelName,
    uid,
    role,
    privilegeExpireTime
  );

  res.json({
    token,
    appId: APP_ID,
    channelName,
    uid,
    expiresAt: privilegeExpireTime
  });
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`Chippi Party Token Server running on port ${PORT}`);
});

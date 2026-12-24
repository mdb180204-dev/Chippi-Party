const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const { isRtcPresenceEvent, validAgoraSignature } = require("./server");

function event(overrides = {}) {
  return {
    productId: 1,
    eventType: 103,
    noticeId: "notice-001",
    payload: { channelName: "chippi_test_room", uid: 12345, clientSeq: 1 },
    ...overrides
  };
}

test("accepts an RTC user-join presence event", () => {
  assert.equal(isRtcPresenceEvent(event()), true);
});

test("accepts an RTC user-leave presence event", () => {
  assert.equal(isRtcPresenceEvent(event({ eventType: 104 })), true);
});

test("rejects unrelated products and event types", () => {
  assert.equal(isRtcPresenceEvent(event({ productId: 2 })), false);
  assert.equal(isRtcPresenceEvent(event({ eventType: 999 })), false);
});

test("rejects missing or invalid channel, UID, and sequence", () => {
  assert.equal(isRtcPresenceEvent(event({ payload: {} })), false);
  assert.equal(isRtcPresenceEvent(event({ payload: { channelName: "x", uid: 0, clientSeq: 1 } })), false);
  assert.equal(isRtcPresenceEvent(event({ payload: { channelName: "x", uid: 4, clientSeq: -1 } })), false);
  assert.equal(isRtcPresenceEvent(event({ payload: { channelName: "x", uid: 4, clientSeq: 1.5 } })), false);
});

test("validates the configured HMAC webhook signature over raw request bytes", () => {
  const secret = "test-agora-webhook-secret";
  const rawBody = Buffer.from(JSON.stringify(event()));
  const signature = crypto.createHmac("sha256", secret).update(rawBody).digest("hex");
  const previous = process.env.AGORA_WEBHOOK_SECRET;
  process.env.AGORA_WEBHOOK_SECRET = secret;
  try {
    assert.equal(validAgoraSignature(rawBody, { headers: { "agora-signature-v2": signature } }), true);
    assert.equal(validAgoraSignature(rawBody, { headers: { "agora-signature-v2": "00".repeat(32) } }), false);
    assert.equal(validAgoraSignature(rawBody, { headers: {} }), false);
    assert.equal(validAgoraSignature(Buffer.from(rawBody.toString()+" "), { headers: { "agora-signature-v2": signature } }), false);
  } finally {
    if (previous === undefined) delete process.env.AGORA_WEBHOOK_SECRET;
    else process.env.AGORA_WEBHOOK_SECRET = previous;
  }
});

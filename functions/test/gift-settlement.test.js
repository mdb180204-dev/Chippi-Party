const test = require('node:test');
const assert = require('node:assert/strict');
const { calculateGiftSettlement } = require('../gift-settlement');

test('normal gift credits recipient with 20% CC cashback and 1:1 Diamonds', () => {
  assert.deepEqual(calculateGiftSettlement({
    senderBalance: 5000,
    receiverBalance: 100,
    receiverDiamonds: 50,
    price: 1000,
    isSelfGift: false
  }), {
    cashback: 200,
    diamonds: 1000,
    senderBalanceAfter: 4000,
    receiverBalanceAfter: 300,
    receiverDiamondsAfter: 1050
  });
});

test('self-gifting applies the same recipient cashback without double credit', () => {
  assert.deepEqual(calculateGiftSettlement({
    senderBalance: 5000,
    receiverBalance: 5000,
    receiverDiamonds: 50,
    price: 1000,
    isSelfGift: true
  }), {
    cashback: 200,
    diamonds: 1000,
    senderBalanceAfter: 4200,
    receiverBalanceAfter: 4200,
    receiverDiamondsAfter: 1050
  });
});

test('cashback rounds down to a whole CC', () => {
  const result = calculateGiftSettlement({
    senderBalance: 1000,
    receiverBalance: 0,
    receiverDiamonds: 0,
    price: 500,
    isSelfGift: false
  });
  assert.equal(result.cashback, 100);
  assert.equal(result.diamonds, 500);
});

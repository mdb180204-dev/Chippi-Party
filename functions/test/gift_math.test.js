const test = require('node:test');
const assert = require('node:assert/strict');
const {
  calculateGiftCashback,
  calculateSelfGiftCcBalance,
} = require('../gift_math');

test('recipient cashback is exactly 20% of each supported gift price', () => {
  const cases = [
    [100, 20], [500, 100], [1000, 200], [5000, 1000],
    [10000, 2000], [50000, 10000], [100000, 20000],
    [500000, 100000], [1000000, 200000], [2000000, 400000],
  ];
  for (const [price, expected] of cases) {
    assert.equal(calculateGiftCashback(price), expected);
  }
});

test('self-gift deducts gift price and returns 20% cashback in CC', () => {
  assert.equal(calculateSelfGiftCcBalance(1000, 500, 100), 600);
});

test('self-gift does not allow spending more CC than available', () => {
  assert.throws(() => calculateSelfGiftCcBalance(499, 500, 100), TypeError);
});

test('cashback rejects invalid prices', () => {
  for (const price of [0, -100, 1.5, Number.MAX_SAFE_INTEGER + 1]) {
    assert.throws(() => calculateGiftCashback(price), TypeError);
  }
});

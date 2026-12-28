function calculateGiftCashback(price) {
  if (!Number.isSafeInteger(price) || price <= 0) {
    throw new TypeError('Gift price must be a positive safe integer.');
  }
  return Math.floor(price * 0.20);
}

function calculateSelfGiftCcBalance(currentCc, giftPrice, cashback) {
  if (![currentCc, giftPrice, cashback].every(Number.isSafeInteger) ||
      currentCc < giftPrice || giftPrice <= 0 || cashback < 0) {
    throw new TypeError('Invalid self-gift wallet amounts.');
  }
  return currentCc - giftPrice + cashback;
}

module.exports = { calculateGiftCashback, calculateSelfGiftCcBalance };

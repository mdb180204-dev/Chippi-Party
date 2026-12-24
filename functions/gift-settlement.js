function calculateGiftSettlement({ senderBalance, receiverBalance, receiverDiamonds, price, isSelfGift }) {
  const cashback = Math.floor(price * 0.20);
  const diamonds = price;
  return {
    cashback,
    diamonds,
    senderBalanceAfter: isSelfGift
      ? senderBalance - price + cashback
      : senderBalance - price,
    receiverBalanceAfter: isSelfGift
      ? senderBalance - price + cashback
      : receiverBalance + cashback,
    receiverDiamondsAfter: receiverDiamonds + diamonds
  };
}

module.exports = { calculateGiftSettlement };

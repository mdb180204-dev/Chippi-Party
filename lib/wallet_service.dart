class WalletService {
  int coinBalance;
  int diamondBalance;

  WalletService({
    this.coinBalance = 0,
    this.diamondBalance = 0,
  });

  // Gift পাঠালে প্রেরকের CC কমবে
  bool sendGift(int giftPrice) {
    if (giftPrice <= 0 || coinBalance < giftPrice) {
      return false;
    }

    coinBalance -= giftPrice;
    return true;
  }

  // প্রাপকের ২০% Cashback
  int calculateCashback(int giftPrice) {
    if (giftPrice <= 0) return 0;
    return (giftPrice * 20) ~/ 100;
  }

  // Gift গ্রহণ করলে Cashback যোগ হবে
  void receiveCashback(int giftPrice) {
    coinBalance += calculateCashback(giftPrice);
  }

  // Gift থেকে Diamond হিসাব
  int calculateDiamonds(int giftPrice) {
    if (giftPrice <= 0) return 0;
    return giftPrice ~/ 2;
  }

  // প্রাপক Gift পেলে Cashback ও Diamond যোগ হবে
  void receiveGift(int giftPrice) {
    if (giftPrice <= 0) return;

    coinBalance += calculateCashback(giftPrice);
    diamondBalance += calculateDiamonds(giftPrice);
  }
}
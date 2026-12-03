
class WalletService {
  int coinBalance;
  int diamondBalance;

  WalletService({
    this.coinBalance = 0,
    this.diamondBalance = 0,
  });

  bool sendGift(int giftPrice) {
    if (giftPrice <= 0 || coinBalance < giftPrice) {
      return false;
    }

    coinBalance -= giftPrice;
    return true;
  }

  int calculateCashback(int giftPrice) {
    if (giftPrice <= 0) return 0;
    return (giftPrice * 20 / 100).round();
  }

  void receiveCashback(int giftPrice) {
    coinBalance += calculateCashback(giftPrice);
  }

  int calculateDiamonds(int giftPrice) {
    if (giftPrice <= 0) return 0;
    return giftPrice ~/ 2;
  }
}

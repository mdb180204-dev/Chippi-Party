import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'wallet_history_screen.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  static const _bg = Color(0xFF120B24);
  static const _panel = Color(0xFF24143B);
  static const _card = Color(0xFF302047);
  static const _pink = Color(0xFFFF4FA3);
  static const _gold = Color(0xFFFFC45C);

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Scaffold(body: Center(child: Text('Please sign in again.')));

    final walletRef = FirebaseFirestore.instance.collection('wallets').doc(user.uid);
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('My Wallet', style: TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: _panel,
        actions: [
          IconButton(
            tooltip: 'Wallet History',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const WalletHistoryScreen()),
            ),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: walletRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Wallet is temporarily unavailable.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          final data = snapshot.data!.data() ?? <String, dynamic>{};
          final cc = (data['ccBalance'] as num?)?.toInt() ?? 0;
          final diamonds = (data['diamondBalance'] as num?)?.toInt() ?? 0;
          final usd = (data['usdBalance'] as num?)?.toDouble() ?? 0;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7138B8), Color(0xFFB52F83), Color(0xFF321B58)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                  boxShadow: const [BoxShadow(color: Color(0x443F1B68), blurRadius: 20, offset: Offset(0, 9))],
                ),
                child: Stack(children: [
                  Positioned(
                    right: -8, top: -12,
                    child: Icon(Icons.account_balance_wallet_rounded, size: 112,
                        color: Colors.white.withValues(alpha: .08)),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.account_balance_wallet_rounded, color: _gold, size: 20),
                      const SizedBox(width: 8),
                      Text('MY WALLET', style: TextStyle(
                        color: Colors.white.withValues(alpha: .82), letterSpacing: 1.6,
                        fontWeight: FontWeight.w800, fontSize: 12,
                      )),
                    ]),
                    const SizedBox(height: 14),
                    const Text('Chippi Coins', style: TextStyle(color: Colors.white70, fontSize: 13)),
                    const SizedBox(height: 3),
                    Text('$cc CC', style: const TextStyle(
                      fontSize: 31, height: 1.15, color: Colors.white,
                      fontWeight: FontWeight.w900, letterSpacing: .2,
                    )),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .18), borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.verified_user_rounded, size: 14, color: _gold),
                        SizedBox(width: 6),
                        Text('Secure platform balance', style: TextStyle(
                          color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600,
                        )),
                      ]),
                    ),
                  ]),
                ]),
              ),
              const SizedBox(height: 20),
              const Text('Your Balances', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _balanceCard('Diamonds', '$diamonds', Icons.diamond_rounded, const Color(0xFF70D7FF))),
                const SizedBox(width: 10),
                Expanded(child: _balanceCard('USD', '\$' + usd.toStringAsFixed(2), Icons.attach_money_rounded, _gold)),
              ]),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _panel, borderRadius: BorderRadius.circular(19),
                  border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .45)),
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 42, height: 42,
                    decoration: BoxDecoration(color: _pink.withValues(alpha: .13), borderRadius: BorderRadius.circular(13)),
                    child: const Icon(Icons.storefront_rounded, color: _pink),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Need more CC?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    SizedBox(height: 5),
                    Text(
                      'Get Chippi Coins directly from an authorized Chippi Party Seller. In-app card payments and direct payment gateways are not available.',
                      style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.45),
                    ),
                  ])),
                ]),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 50,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF8754B5)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const WalletHistoryScreen()),
                  ),
                  icon: const Icon(Icons.receipt_long_rounded),
                  label: const Text('View Wallet History', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 12),
              const Text('Balances update after verified platform transactions.',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          );
        },
      ),
    );
  }

  Widget _balanceCard(String title, String balance, IconData icon, Color accent) => Container(
    constraints: const BoxConstraints(minHeight: 112),
    padding: const EdgeInsets.fromLTRB(13, 14, 10, 13),
    decoration: BoxDecoration(
      color: _card, borderRadius: BorderRadius.circular(18),
      border: Border.all(color: accent.withValues(alpha: .22)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 34, height: 34,
        decoration: BoxDecoration(color: accent.withValues(alpha: .13), borderRadius: BorderRadius.circular(11)),
        child: Icon(icon, color: accent, size: 20),
      ),
      const Spacer(),
      Text(title, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 3),
      FittedBox(
        fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
        child: Text(balance, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: Colors.white)),
      ),
    ]),
  );
}

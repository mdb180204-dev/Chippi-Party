import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class DailySignInScreen extends StatefulWidget {
  const DailySignInScreen({super.key});

  @override
  State<DailySignInScreen> createState() => _DailySignInScreenState();
}

class _DailySignInScreenState extends State<DailySignInScreen> {
  static const _bg = Color(0xFF120B24);
  static const _panel = Color(0xFF24143B);
  static const _orange = Color(0xFFFF9A36);
  Timer? _clock;
  Duration _remaining = Duration.zero;
  bool _claiming = false;

  DocumentReference<Map<String, dynamic>> get _config =>
      FirebaseFirestore.instance.collection('appConfig').doc('dailySignIn');

  DocumentReference<Map<String, dynamic>> get _state =>
      FirebaseFirestore.instance.collection('users')
          .doc(FirebaseAuth.instance.currentUser!.uid)
          .collection('dailySignIn').doc('state');

  @override
  void initState() {
    super.initState();
    _updateCountdown();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _updateCountdown());
  }

  void _updateCountdown() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 3));
    final next = DateTime.utc(now.year, now.month, now.day + 1)
        .subtract(const Duration(hours: 3));
    if (mounted) setState(() => _remaining = next.difference(DateTime.now().toUtc()));
  }

  String get _countdown {
    final h = _remaining.inHours.toString().padLeft(2, '0');
    final m = (_remaining.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_remaining.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Future<void> _claim() async {
    if (_claiming) return;
    setState(() => _claiming = true);
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('claimDailySignIn').call();
      if (!mounted) return;
      final data = Map<String, dynamic>.from(result.data as Map);
      final rewardName = (data['rewardName'] ?? 'special reward').toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reward claimed: $rewardName. Check your Backpack.')),
      );
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Could not claim today’s reward.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not claim today’s reward. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(backgroundColor: _panel, title: const Text('Daily Sign-in')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _config.snapshots(),
        builder: (context, configSnap) {
          if (configSnap.hasError) {
            return const Center(child: Text('Daily rewards are temporarily unavailable.'));
          }
          if (!configSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final config = configSnap.data!.data() ?? {};
          final rawRewards = config['rewards'];
          final rewards = rawRewards is List
              ? rawRewards.whereType<Map>().map((v) => Map<String, dynamic>.from(v)).toList()
              : <Map<String, dynamic>>[];
          final configured = rewards.length == 7 && rewards.every((r) =>
              const ['frame', 'entry', 'gift', 'special'].contains(r['type']) &&
              (r['id'] is String) && (r['id'] as String).isNotEmpty &&
              (r['name'] is String) && (r['name'] as String).isNotEmpty);
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: _state.snapshots(),
            builder: (context, stateSnap) {
              final state = stateSnap.data?.data() ?? {};
              final lastDate = (state['lastClaimDate'] ?? '').toString();
              final today = DateTime.now().toUtc().add(const Duration(hours: 3));
              String key(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
              final todayKey = key(today);
              final alreadyClaimed = lastDate == todayKey;
              final streak = (state['streak'] as num?)?.toInt() ?? 0;
              final yesterdayKey = key(today.subtract(const Duration(days: 1)));
              final nextDay = alreadyClaimed ? 0 : (lastDate == yesterdayKey ? (streak % 7) + 1 : 1);
              final claimedDays = (state['claimedDays'] is List)
                  ? (state['claimedDays'] as List).whereType<num>().map((v) => v.toInt()).toSet()
                  : <int>{};
              return ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFA33D), Color(0xFFE66A31), Color(0xFFB83D65)],
                        begin: Alignment.topLeft, end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Daily Sign-in', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                      const SizedBox(height: 6),
                      const Text('Get a chance to win a prize', style: TextStyle(color: Colors.white)),
                      const SizedBox(height: 14),
                      Row(children: [
                        const Icon(Icons.timer_outlined, color: Colors.white),
                        const SizedBox(width: 8),
                        Text('Refreshes in  $_countdown', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  const Text('Your 7-day rewards', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 7,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.05),
                    itemBuilder: (context, index) {
                      final day = index + 1;
                      final reward = configured ? rewards[index] : null;
                      final isClaimed = claimedDays.contains(day) && (day != nextDay || alreadyClaimed);
                      final isToday = nextDay == day && !alreadyClaimed;
                      final type = (reward?['type'] ?? '').toString();
                      final icon = type == 'frame' ? Icons.account_circle_outlined
                          : type == 'entry' ? Icons.auto_awesome
                          : type == 'gift' ? Icons.card_giftcard : Icons.redeem;
                      return Container(
                        decoration: BoxDecoration(
                          color: isToday ? const Color(0xFF59306F) : _panel,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: isToday ? _orange : Colors.white12, width: isToday ? 2 : 1),
                        ),
                        child: Stack(alignment: Alignment.center, children: [
                          Padding(
                            padding: const EdgeInsets.all(7),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Text('Day $day', style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 7),
                              Icon(icon, color: _orange, size: 27),
                              const SizedBox(height: 5),
                              Text(reward?['name']?.toString() ?? '—',
                                textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12)),
                            ]),
                          ),
                          if (isClaimed)
                            const Positioned(right: 7, top: 7, child: Icon(Icons.check_circle, color: Color(0xFF35D07F), size: 21)),
                        ]),
                      );
                    },
                  ),
                  const SizedBox(height: 22),
                  SizedBox(height: 52, child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: _orange, foregroundColor: const Color(0xFF32144F)),
                    onPressed: (!configured || alreadyClaimed || _claiming || stateSnap.connectionState == ConnectionState.waiting) ? null : _claim,
                    child: Text(_claiming ? 'Please wait...' : alreadyClaimed ? 'Come back tomorrow' : 'Claim Reward',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  )),
                  if (!configured)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text('Special rewards are being configured. Please check back soon.',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

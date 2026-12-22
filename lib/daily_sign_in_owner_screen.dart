import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class DailySignInOwnerScreen extends StatefulWidget {
  const DailySignInOwnerScreen({super.key});
  @override
  State<DailySignInOwnerScreen> createState() => _DailySignInOwnerScreenState();
}

class _DailySignInOwnerScreenState extends State<DailySignInOwnerScreen> {
  static const _bg = Color(0xFF120B24);
  static const _panel = Color(0xFF24143B);
  static const _types = ['frame', 'entry', 'gift', 'special'];
  final _ids = List.generate(7, (_) => TextEditingController());
  final _names = List.generate(7, (_) => TextEditingController());
  final _descriptions = List.generate(7, (_) => TextEditingController());
  final _assetIds = List.generate(7, (_) => TextEditingController());
  final _typeValues = List<String>.filled(7, 'frame');
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final status = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('getDailySignInAdminStatus').call();
      if ((status.data as Map)['isOwner'] != true) {
        setState(() { _error = 'Only the Owner can open this page.'; _loading = false; });
        return;
      }
      final snap = await FirebaseFirestore.instance.collection('appConfig').doc('dailySignIn').get();
      final rewards = snap.data()?['rewards'];
      if (rewards is List) {
        for (var i = 0; i < rewards.length && i < 7; i++) {
          if (rewards[i] is! Map) continue;
          final item = Map<String, dynamic>.from(rewards[i] as Map);
          _ids[i].text = (item['id'] ?? '').toString();
          _names[i].text = (item['name'] ?? '').toString();
          _descriptions[i].text = (item['description'] ?? '').toString();
          _assetIds[i].text = (item['assetId'] ?? '').toString();
          if (_types.contains(item['type'])) _typeValues[i] = item['type'];
        }
      }
    } catch (_) {
      _error = 'Could not load reward settings. Please try again.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final rewards = <Map<String, dynamic>>[];
    for (var i = 0; i < 7; i++) {
      final id = _ids[i].text.trim();
      final name = _names[i].text.trim();
      if (id.isEmpty || name.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Enter an item ID and name for Day ${i + 1}.')));
        return;
      }
      rewards.add({
        'id': id,
        'type': _typeValues[i],
        'name': name,
        'description': _descriptions[i].text.trim(),
        if (_assetIds[i].text.trim().isNotEmpty) 'assetId': _assetIds[i].text.trim(),
      });
    }
    setState(() => _saving = true);
    try {
      await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('updateDailySignInRewards').call({'rewards': rewards});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Daily rewards saved successfully.')),
      );
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not save rewards.')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save rewards. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    for (final c in [..._ids, ..._names, ..._descriptions, ..._assetIds]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(title: const Text('Daily Sign-in Rewards'), backgroundColor: _panel),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, textAlign: TextAlign.center))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text('Configure seven special rewards. Coins are not supported.',
                      style: TextStyle(color: Colors.white70)),
                    const SizedBox(height: 12),
                    for (var i = 0; i < 7; i++)
                      Card(
                        color: _panel,
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Day ${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              value: _typeValues[i],
                              decoration: const InputDecoration(labelText: 'Reward type'),
                              items: _types.map((v) => DropdownMenuItem(value: v, child: Text(v.toUpperCase()))).toList(),
                              onChanged: (v) { if (v != null) setState(() => _typeValues[i] = v); },
                            ),
                            const SizedBox(height: 8),
                            TextField(controller: _ids[i], decoration: const InputDecoration(labelText: 'Catalog item ID')),
                            TextField(controller: _names[i], decoration: const InputDecoration(labelText: 'Display name')),
                            TextField(controller: _descriptions[i], decoration: const InputDecoration(labelText: 'Description')),
                            TextField(controller: _assetIds[i], decoration: const InputDecoration(labelText: 'Asset ID (optional)')),
                          ]),
                        ),
                      ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Saving...' : 'Save 7-Day Rewards'),
                    ),
                  ],
                ),
    );
  }
}

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'owner_identifier_admin_screen.dart';

class OwnerPlatformAdminScreen extends StatefulWidget {
  const OwnerPlatformAdminScreen({super.key});

  @override
  State<OwnerPlatformAdminScreen> createState() => _OwnerPlatformAdminScreenState();
}

class _OwnerPlatformAdminScreenState extends State<OwnerPlatformAdminScreen> {
  final _id = TextEditingController();
  final _reason = TextEditingController();
  final _parentId = TextEditingController();
  final _mintAmount = TextEditingController();
  final _mintReason = TextEditingController();
  Map<String, dynamic>? _treasury;
  List<Map<String, dynamic>> _ledger = [];
  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _audit = [];
  String? _accountCursor;
  String? _auditCursor;
  bool _accountsMore = false;
  bool _auditMore = false;
  String _role = 'Manager';
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadTreasury();
  }

  @override
  void dispose() {
    _id.dispose();
    _reason.dispose();
    _parentId.dispose();
    _mintAmount.dispose();
    _mintReason.dispose();
    super.dispose();
  }


  Future<void> _loadTreasury() async {
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('getCcTreasurySummary').call();
      final ledgerResult = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('getCcSupplyLedger').call();
      if (mounted) setState(() {
        _treasury = Map<String, dynamic>.from(result.data as Map);
        _ledger = (ledgerResult.data['entries'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not load CC Treasury.');
    }
  }

  Future<void> _loadOwnerAccounts({bool next = false}) async {
    setState(() { _busy = true; _message = null; });
    try {
      final payload = <String, dynamic>{'limit': 40};
      if (next && _accountCursor != null) payload['cursor'] = _accountCursor;
      final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('ownerGetFinancialOverview').call(payload);
      final data = Map<String, dynamic>.from(result.data as Map);
      final rows = (data['accounts'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (!mounted) return;
      setState(() {
        _accounts = next ? [..._accounts, ...rows] : rows;
        _accountCursor = data['nextCursor'] as String?;
        _accountsMore = data['hasMore'] == true;
      });
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _message = e.message ?? 'Could not load Owner financial overview.');
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not load Owner financial overview.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadOwnerAudit({bool next = false}) async {
    setState(() { _busy = true; _message = null; });
    try {
      final payload = <String, dynamic>{'limit': 40};
      if (next && _auditCursor != null) payload['cursor'] = _auditCursor;
      final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('ownerGetAuditLogs').call(payload);
      final data = Map<String, dynamic>.from(result.data as Map);
      final rows = (data['entries'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (!mounted) return;
      setState(() {
        _audit = next ? [..._audit, ...rows] : rows;
        _auditCursor = data['nextCursor'] as String?;
        _auditMore = data['hasMore'] == true;
      });
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _message = e.message ?? 'Could not load Owner audit log.');
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not load Owner audit log.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  Future<void> _mintCc() async {
    final amount = int.tryParse(_mintAmount.text.trim());
    if (amount == null || amount <= 0 || _mintReason.text.trim().length < 3) {
      setState(() => _message = 'Enter a valid whole CC amount and minting reason.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('ownerMintCc').call({'amount': amount, 'reason': _mintReason.text.trim()});
      if (!mounted) return;
      setState(() {
        _message = 'Minted $amount CC. Treasury balance: ${result.data['treasuryBalance']} CC.';
        _treasury = {'balance': result.data['treasuryBalance']};
      });
      _mintAmount.clear();
      _mintReason.clear();
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _message = e.message ?? 'Mint failed.');
    } catch (_) {
      if (mounted) setState(() => _message = 'Mint failed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(String action) async {
    final id = _id.text.trim();
    if (id.isEmpty) {
      setState(() => _message = 'Enter the target public User ID.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      final functions = FirebaseFunctions.instanceFor(region: 'asia-south1');
      final callable = functions.httpsCallable(action);
      final payload = <String, dynamic>{'targetPublicId': id};
      if (action == 'ownerSetPlatformRole') {
        payload['role'] = _role;
        if (_role != 'Manager' && _role != 'User') payload['parentPublicId'] = _parentId.text.trim();
      }
      if (action == 'ownerBanUser') payload['reason'] = _reason.text.trim();
      final result = await callable.call(payload);
      if (!mounted) return;
      setState(() => _message = action == 'ownerSetPlatformRole'
          ? 'Role updated: ${result.data['role']}'
          : action == 'ownerBanUser' ? 'Account banned.' : 'Account unbanned.');
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _message = e.message ?? 'Request failed.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not complete the request.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const roles = ['User', 'Manager', 'Super Admin', 'Admin', 'BD', 'Agency', 'Host', 'Seller'];
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Owner Platform Control'), backgroundColor: const Color(0xFF24143B)),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text('Only the Owner account can perform these actions. Every change is recorded in the audit log.',
              style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 18),
          Card(
            color: const Color(0xFF302047),
            child: ListTile(
              leading: const Icon(Icons.badge, color: Colors.amber),
              title: const Text('Public User ID / Room ID Control'),
              subtitle: const Text('Assign custom public IDs separately from Firebase internal IDs'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerIdentifierAdminScreen())),
            ),
          ),
          const SizedBox(height: 18),
          TextField(controller: _id, decoration: const InputDecoration(
            labelText: 'Target public User ID',
            helperText: 'Use the public ID, not the internal Firebase UID.',
            border: OutlineInputBorder(),
          )),
          const SizedBox(height: 16),
          const Text('Assign platform role', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _role,
            items: roles.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
            onChanged: _busy ? null : (v) { if (v != null) setState(() => _role = v); },
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          if (_role != 'Manager' && _role != 'User') ...[
            const SizedBox(height: 10),
            TextField(controller: _parentId, decoration: const InputDecoration(
              labelText: 'Parent manager User ID',
              helperText: 'The parent must have the correct higher role for this assignment.',
              border: OutlineInputBorder(),
            )),
          ],
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _busy ? null : () => _run('ownerSetPlatformRole'),
            icon: const Icon(Icons.admin_panel_settings),
            label: const Text('Save role'),
          ),

          const Divider(height: 32),
          const Text('CC Treasury (Owner only)', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_treasury != null)
            Text('Available: ${(_treasury!['balance'] as num? ?? 0).toInt()} CC'),
          TextField(controller: _mintAmount, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'CC amount to mint', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          TextField(controller: _mintReason, maxLength: 240,
            decoration: const InputDecoration(labelText: 'Minting reason', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: _busy ? null : _mintCc,
            icon: const Icon(Icons.add_circle), label: const Text('Mint CC to Treasury')),

          const SizedBox(height: 12),
          const Text('Recent CC Supply Ledger', style: TextStyle(fontWeight: FontWeight.bold)),
          if (_ledger.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No minting entries yet.', style: TextStyle(color: Colors.white60))),
          ..._ledger.map((entry) => ListTile(
            dense: true,
            leading: const Icon(Icons.receipt_long, color: Colors.pinkAccent),
            title: Text('+ ${entry['amount']} CC • ${entry['type']}'),
            subtitle: Text('${entry['reason']}'),
            trailing: Text('Bal. ${entry['balanceAfter']}'),
          )),

          const Divider(height: 32),
          const Text('Owner Financial Overview', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _busy ? null : () => _loadOwnerAccounts(), icon: const Icon(Icons.account_balance_wallet), label: const Text('Load wallet accounts')),
          ..._accounts.map((account) => ListTile(
            dense: true,
            leading: Icon(account['banned'] == true ? Icons.block : Icons.person, color: account['banned'] == true ? Colors.redAccent : Colors.pinkAccent),
            title: Text('${account['name']} • ${account['userId']}'),
            subtitle: Text('${account['role']} • CC ${account['ccBalance']} • Diamonds ${account['diamondBalance']} • Crystals ${account['crystalBalance']}'),
            trailing: Text('\$ ${(account['usdBalance'] as num? ?? 0).toStringAsFixed(2)}'),
          )),
          if (_accountsMore) TextButton(onPressed: _busy ? null : () => _loadOwnerAccounts(next: true), child: const Text('Load more accounts')),

          const Divider(height: 32),
          const Text('Owner Audit Log', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _busy ? null : () => _loadOwnerAudit(), icon: const Icon(Icons.receipt_long), label: const Text('Load audit log')),
          ..._audit.map((entry) => ListTile(
            dense: true,
            title: Text('${entry['action']}'),
            subtitle: Text('Target: ${entry['targetPublicId']} • ${entry['reason']}'),
            trailing: Text('${entry['amount']}'),
          )),
          if (_auditMore) TextButton(onPressed: _busy ? null : () => _loadOwnerAudit(next: true), child: const Text('Load more audit entries')),

          const Divider(height: 32),
          const Text('Account ban controls', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(controller: _reason, maxLength: 240, decoration: const InputDecoration(
            labelText: 'Ban reason',
            border: OutlineInputBorder(),
          )),
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade800),
            onPressed: _busy ? null : () => _run('ownerBanUser'),
            icon: const Icon(Icons.block),
            label: const Text('Ban account'),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run('ownerUnbanUser'),
            icon: const Icon(Icons.lock_open),
            label: const Text('Unban account'),
          ),
          if (_busy) const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          if (_message != null) Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_message!, style: const TextStyle(color: Colors.pinkAccent)),
          ),
        ],
      ),
    );
  }
}

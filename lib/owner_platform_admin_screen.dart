import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class OwnerPlatformAdminScreen extends StatefulWidget {
  const OwnerPlatformAdminScreen({super.key});

  @override
  State<OwnerPlatformAdminScreen> createState() => _OwnerPlatformAdminScreenState();
}

class _OwnerPlatformAdminScreenState extends State<OwnerPlatformAdminScreen> {
  final _id = TextEditingController();
  final _reason = TextEditingController();
  final _parentId = TextEditingController();
  String _role = 'Manager';
  String? _message;
  bool _busy = false;

  @override
  void dispose() {
    _id.dispose();
    _reason.dispose();
    _parentId.dispose();
    super.dispose();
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
    const roles = ['User', 'Manager', 'Super Admin', 'Admin', 'BD', 'Agency', 'Host'];
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Owner Platform Control'), backgroundColor: const Color(0xFF24143B)),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text('Only the Owner account can perform these actions. Every change is recorded in the audit log.',
              style: TextStyle(color: Colors.white70)),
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

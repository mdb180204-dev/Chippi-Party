import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class OwnerIdentifierAdminScreen extends StatefulWidget {
  const OwnerIdentifierAdminScreen({super.key});
  @override
  State<OwnerIdentifierAdminScreen> createState() => _OwnerIdentifierAdminScreenState();
}

class _OwnerIdentifierAdminScreenState extends State<OwnerIdentifierAdminScreen> {
  final _targetController = TextEditingController();
  final _idController = TextEditingController();
  bool _roomId = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _targetController.dispose();
    _idController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final target = _targetController.text.trim();
    final value = _idController.text.trim();
    if (target.isEmpty || value.isEmpty) {
      setState(() => _message = 'Enter both the target and the new ID.');
      return;
    }
    if (value.runes.length > 32 || value.contains('/') || value.contains('\\\\') || value.runes.any((r) => r < 32 || r == 127)) {
      setState(() => _message = 'Use up to 32 characters. Slashes and control characters are not allowed.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      final callable = FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable(_roomId ? 'ownerSetRoomId' : 'ownerSetUserId');
      final result = await callable.call(_roomId
          ? <String, dynamic>{'currentRoomId': target, 'roomId': value}
          : <String, dynamic>{'targetPublicId': target, 'userId': value});
      if (!mounted) return;
      final savedId = _roomId ? result.data['roomId'] : result.data['userId'];
      setState(() => _message = 'Saved successfully: ' + savedId.toString());
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _message = e.message ?? 'Permission denied or request failed.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _message = 'Could not save the ID. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Owner ID Control'), backgroundColor: const Color(0xFF24143B)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Change a public User ID or Room ID. Only the Owner account can complete this action.',
              style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 20),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('User ID'), icon: Icon(Icons.person)),
              ButtonSegment(value: true, label: Text('Room ID'), icon: Icon(Icons.mic)),
            ],
            selected: {_roomId},
            onSelectionChanged: _busy ? null : (value) => setState(() { _roomId = value.first; _message = null; }),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _targetController,
            decoration: InputDecoration(
              labelText: _roomId ? 'Current public Room ID' : 'Current public User ID',
              helperText: _roomId ? 'Enter the room ID currently shown in the app.' : 'Enter the user ID currently shown on the profile.',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _idController,
            decoration: InputDecoration(
              labelText: _roomId ? 'New public Room ID' : 'New public User ID',
              helperText: 'Up to 32 Unicode letters, numbers, spaces, dots, _ or -. Same value may exist in the other ID namespace.',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _busy ? null : _save,
            icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save),
            label: Text(_busy ? 'Saving...' : 'Save ID'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 14),
            Text(_message!, style: const TextStyle(color: Colors.pinkAccent)),
          ],
        ],
      ),
    );
  }
}

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class OwnerConfigurationScreen extends StatefulWidget {
  const OwnerConfigurationScreen({super.key});

  @override
  State<OwnerConfigurationScreen> createState() => _OwnerConfigurationScreenState();
}

class _OwnerConfigurationScreenState extends State<OwnerConfigurationScreen> {
  final _functions = FirebaseFunctions.instanceFor(region: 'asia-south1');
  bool _loading = true;
  bool _saving = false;
  bool _maintenance = false;
  bool _roomCreation = true;
  bool _bossRoom = true;
  bool _chippiRoom = true;
  bool _birthdayRoom = true;
  final Set<int> _seats = {3, 5, 10, 16, 20, 30};
  String _maintenanceMessage = 'Chippi Party is temporarily under maintenance.';
  String _supportText = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final result = await _functions.httpsCallable('getPlatformConfig').call();
      final settings = Map<String, dynamic>.from(result.data['settings'] ?? {});
      final maintenance = Map<String, dynamic>.from(settings['maintenance'] ?? {});
      final rooms = Map<String, dynamic>.from(settings['rooms'] ?? {});
      final support = Map<String, dynamic>.from(settings['support'] ?? {});
      if (!mounted) return;
      setState(() {
        _maintenance = maintenance['enabled'] == true;
        _maintenanceMessage = (maintenance['message'] ?? _maintenanceMessage).toString();
        _roomCreation = rooms['creationEnabled'] != false;
        final categories = List<String>.from(rooms['allowedCategories'] ?? ['Boss Room', 'Chippi Room', 'Birthday Room']);
        _bossRoom = categories.contains('Boss Room');
        _chippiRoom = categories.contains('Chippi Room');
        _birthdayRoom = categories.contains('Birthday Room');
        _seats
          ..clear()
          ..addAll(List<int>.from(rooms['allowedSeatCounts'] ?? [3, 5, 10, 16, 20, 30]));
        _supportText = (support['contactText'] ?? '').toString();
        _loading = false;
      });
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showError(e.code == 'permission-denied'
          ? 'Owner access is required for this panel.'
          : (e.message ?? 'Could not load platform settings.'));
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showError('Could not load platform settings.');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    final categories = <String>[
      if (_bossRoom) 'Boss Room',
      if (_chippiRoom) 'Chippi Room',
      if (_birthdayRoom) 'Birthday Room',
    ];
    if (categories.isEmpty || _seats.isEmpty) {
      _showError('Keep at least one room category and one seat option enabled.');
      return;
    }
    setState(() => _saving = true);
    try {
      await _functions.httpsCallable('updatePlatformConfig').call({
        'settings': {
          'maintenance': {'enabled': _maintenance, 'message': _maintenanceMessage},
          'rooms': {
            'creationEnabled': _roomCreation,
            'allowedCategories': categories,
            'allowedSeatCounts': (_seats.toList()..sort()),
          },
          'profile': {'maxPhotoBytes': 5242880},
          'support': {'contactText': _supportText},
        }
      });
      if (mounted) _showError('Platform settings saved.');
    } on FirebaseFunctionsException catch (e) {
      if (mounted) _showError(e.message ?? 'Could not save settings.');
    } catch (_) {
      if (mounted) _showError('Could not save settings.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _switch(String title, bool value, ValueChanged<bool> changed, {String? subtitle}) {
    return SwitchListTile(
      value: value,
      onChanged: _saving ? null : changed,
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      activeColor: Colors.pinkAccent,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Owner Configuration'), backgroundColor: const Color(0xFF24143B)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF7138B8), Color(0xFFB52F83), Color(0xFF321B58)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.admin_panel_settings_rounded, color: Color(0xFFFFC45C), size: 30),
                    SizedBox(height: 8),
                    Text('Owner Control Center',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                    SizedBox(height: 4),
                    Text('Manage platform availability, audio room options and official support details.',
                      style: TextStyle(color: Color(0xFFEEDFFF), fontSize: 12, height: 1.4)),
                  ]),
                ),
                const SizedBox(height: 14),
                Card(
                  color: const Color(0xFF24143B),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const ListTile(leading: Icon(Icons.tune_rounded, color: Color(0xFFFF4FA3)), title: Text('Platform Control', style: TextStyle(fontWeight: FontWeight.w800)), subtitle: Text('Global availability and maintenance notice')),
                    _switch('Maintenance Mode', _maintenance, (v) => setState(() => _maintenance = v),
                        subtitle: 'Enable or disable platform maintenance mode.'),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: TextFormField(
                        initialValue: _maintenanceMessage,
                        decoration: const InputDecoration(labelText: 'Maintenance message'),
                        maxLength: 240,
                        onChanged: (v) => _maintenanceMessage = v,
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                Card(
                  color: const Color(0xFF24143B),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const ListTile(leading: Icon(Icons.mic_rounded, color: Color(0xFFFF4FA3)), title: Text('Audio Room Settings', style: TextStyle(fontWeight: FontWeight.w800)), subtitle: Text('Room types and microphone seat options')),
                    _switch('Allow room creation', _roomCreation, (v) => setState(() => _roomCreation = v)),
                    _switch('Boss Room', _bossRoom, (v) => setState(() => _bossRoom = v)),
                    _switch('Chippi Room', _chippiRoom, (v) => setState(() => _chippiRoom = v)),
                    _switch('Birthday Room', _birthdayRoom, (v) => setState(() => _birthdayRoom = v)),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text('Available microphone seat counts', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white70)),
                    ),
                    ...[3, 5, 10, 16, 20, 30].map((n) => CheckboxListTile(
                      value: _seats.contains(n),
                      title: Text('$n seats'),
                      activeColor: Colors.pinkAccent,
                      onChanged: _saving ? null : (v) => setState(() {
                        if (v == true) { _seats.add(n); } else { _seats.remove(n); }
                      }),
                    )),
                  ]),
                ),
                const SizedBox(height: 12),
                Card(
                  color: const Color(0xFF24143B),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextFormField(
                      initialValue: _supportText,
                      decoration: const InputDecoration(prefixIcon: Icon(Icons.support_agent_rounded, color: Color(0xFFFF4FA3)), labelText: 'Support contact information', helperText: 'This text is saved as platform support information.'),
                      maxLength: 500,
                      maxLines: 3,
                      onChanged: (v) => _supportText = v,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_rounded),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: const Color(0xFF922D83), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                  label: Text(_saving ? 'Saving...' : 'Save platform settings'),
                ),
              ],
            ),
    );
  }
}

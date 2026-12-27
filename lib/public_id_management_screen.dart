import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class PublicIdManagementScreen extends StatefulWidget {
  const PublicIdManagementScreen({super.key});

  @override
  State<PublicIdManagementScreen> createState() => _PublicIdManagementScreenState();
}

class _PublicIdManagementScreenState extends State<PublicIdManagementScreen> {
  final _functions = FirebaseFunctions.instanceFor(region: 'asia-south1');
  late Future<List<Map<String, dynamic>>> _tickets = _loadTickets();
  bool _busy = false;

  Future<List<Map<String, dynamic>>> _loadTickets() async {
    final result = await _functions.httpsCallable('listPublicIdFeedbackTickets').call();
    final data = Map<String, dynamic>.from(result.data as Map);
    return (data['tickets'] as List? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> _changeId(Map<String, dynamic> ticket) async {
    final current = TextEditingController();
    final replacement = TextEditingController();
    String kind = 'user';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF24143B),
          title: const Text('Change public ID'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                value: kind,
                decoration: const InputDecoration(labelText: 'ID type'),
                items: const [
                  DropdownMenuItem(value: 'user', child: Text('User ID')),
                  DropdownMenuItem(value: 'room', child: Text('Room Number')),
                ],
                onChanged: (value) => setDialogState(() => kind = value ?? 'user'),
              ),
              const SizedBox(height: 10),
              TextField(controller: current, decoration: const InputDecoration(labelText: 'Current ID / Room Number')),
              const SizedBox(height: 10),
              TextField(
                controller: replacement,
                maxLength: 32,
                decoration: const InputDecoration(labelText: 'New ID / Name (1–32 characters)'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Apply change')),
          ],
        ),
      ),
    );
    if (confirmed != true) {
      current.dispose();
      replacement.dispose();
      return;
    }
    final oldId = current.text.trim();
    final newId = replacement.text.trim();
    current.dispose();
    replacement.dispose();
    if (oldId.isEmpty || newId.length > 32 || newId.isEmpty || newId.trim() != newId || newId.contains('/')) {
      _message('Enter the current ID and a new name or number with 1–32 characters.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _functions.httpsCallable('reassignPublicIdentifier').call({
        'identifierType': kind,
        'currentPublicId': oldId,
        'newPublicId': newId,
        'feedbackTicketId': ticket['ticketId'],
      });
      if (!mounted) return;
      setState(() => _tickets = _loadTickets());
      _message('Public ID updated successfully.');
    } on FirebaseFunctionsException catch (error) {
      _message(error.message ?? 'Could not change the public ID.');
    } catch (_) {
      _message('Could not change the public ID. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF120B24),
    appBar: AppBar(
      title: const Text('User ID & Room Number Requests'),
      backgroundColor: const Color(0xFF24143B),
      actions: [IconButton(onPressed: _busy ? null : () => setState(() => _tickets = _loadTickets()), icon: const Icon(Icons.refresh))],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _tickets,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Could not load requests: ${snapshot.error}'));
        final tickets = snapshot.data ?? const [];
        if (tickets.isEmpty) return const Center(child: Text('No pending User ID or Room Number feedback.'));
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: tickets.length,
          itemBuilder: (context, index) {
            final ticket = tickets[index];
            return Card(
              color: const Color(0xFF24143B),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Request #${ticket['ticketId']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFFF75B8))),
                  const SizedBox(height: 8),
                  Text(ticket['message']?.toString() ?? ''),
                  const SizedBox(height: 8),
                  Text('User account: ${ticket['userUid']}', style: const TextStyle(color: Colors.white60, fontSize: 11)),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : () => _changeId(ticket),
                      icon: const Icon(Icons.edit),
                      label: const Text('Change ID'),
                    ),
                  ),
                ]),
              ),
            );
          },
        );
      },
    ),
  );
}

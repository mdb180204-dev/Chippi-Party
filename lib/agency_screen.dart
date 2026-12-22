import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class AgencyScreen extends StatefulWidget {
  const AgencyScreen({super.key});

  @override
  State<AgencyScreen> createState() => _AgencyScreenState();
}

class _AgencyScreenState extends State<AgencyScreen> {
  final TextEditingController _userIdController = TextEditingController();
  bool _loading = false;
  String? _message;
  List<Map<String, dynamic>> _hosts = [];
  List<Map<String, dynamic>> _invitations = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  @override
  void dispose() {
    _userIdController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    setState(() => _loading = true);
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('getAgencyDashboard').call();
      final data = Map<String, dynamic>.from(result.data as Map);
      if (!mounted) return;
      setState(() {
        _hosts = List<Map<String, dynamic>>.from(
          (data['hosts'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
        _invitations = List<Map<String, dynamic>>.from(
          (data['pendingInvitations'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
        _message = null;
      });
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'permission-denied') {
        await _loadMyInvitations();
        if (mounted) setState(() => _message = null);
        return;
      }
      if (!mounted) return;
      setState(() => _message = e.message ?? 'Agency dashboard is unavailable.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not load Agency dashboard. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _inviteHost() async {
    final publicId = _userIdController.text.trim();
    if (publicId.isEmpty) {
      setState(() => _message = 'Enter a User ID first.');
      return;
    }
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('createAgencyInvitation')
          .call({'targetPublicId': publicId});
      _userIdController.clear();
      if (!mounted) return;
      setState(() => _message = 'Invitation sent. The user must accept it.');
      await _loadDashboard();
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _message = e.message ?? 'Could not send invitation.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not send invitation. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _respond(String invitationId, String decision) async {
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('respondAgencyInvitation')
          .call({'invitationId': invitationId, 'decision': decision});
      if (!mounted) return;
      setState(() => _message = decision == 'accept'
          ? 'You joined the Agency as a Host.'
          : 'Invitation declined.');
      await _loadMyInvitations();
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _message = e.message ?? 'Could not respond to invitation.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not respond to invitation.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMyInvitations() async {
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('getMyAgencyInvitations').call();
      final data = Map<String, dynamic>.from(result.data as Map);
      if (!mounted) return;
      setState(() {
        _invitations = List<Map<String, dynamic>>.from(
          (data['invitations'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
      });
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _message = e.message ?? 'Could not load invitations.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not load invitations.');
    }
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Agency & Host Management'),
        backgroundColor: const Color(0xFF24143B),
        actions: [
          IconButton(onPressed: _loading ? null : _loadDashboard,
            icon: const Icon(Icons.refresh), tooltip: 'Refresh'),
          IconButton(onPressed: _loading ? null : _loadMyInvitations,
            icon: const Icon(Icons.mail_outline), tooltip: 'My invitations'),
        ],
      ),
      body: AbsorbPointer(
        absorbing: _loading,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Card(
              color: Color(0xFF302047),
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Row(children: [
                  Icon(Icons.business_center, color: Colors.pinkAccent, size: 38),
                  SizedBox(width: 12),
                  Expanded(child: Text('Invite users to join your Agency. A user becomes a Host only after accepting the invitation.',
                    style: TextStyle(fontWeight: FontWeight.w500))),
                ]),
              ),
            ),
            if (_message != null) Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_message!, style: const TextStyle(color: Colors.amberAccent)),
            ),
            _sectionTitle('Invite a Host'),
            TextField(
              controller: _userIdController,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _inviteHost(),
              decoration: InputDecoration(
                hintText: 'Enter User ID',
                filled: true,
                fillColor: const Color(0xFF302047),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                suffixIcon: IconButton(
                  onPressed: _inviteHost,
                  icon: const Icon(Icons.send, color: Colors.pinkAccent),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text('The invited user keeps control and must accept before becoming your Host.',
              style: TextStyle(color: Colors.white60, fontSize: 12)),
            _sectionTitle('Active Hosts'),
            if (_loading && _hosts.isEmpty) const Center(child: CircularProgressIndicator())
            else if (_hosts.isEmpty) const Text('No active Hosts yet.', style: TextStyle(color: Colors.white60))
            else ..._hosts.map((host) => Card(
              color: const Color(0xFF302047),
              child: ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0xFF4A2674), child: Icon(Icons.mic, color: Colors.pinkAccent)),
                title: Text('User ID: ${host['publicId'] ?? '—'}'),
                subtitle: const Text('Active Host'),
                trailing: const Icon(Icons.verified, color: Colors.greenAccent),
              ),
            )),
            _sectionTitle('Pending Invitations'),
            if (_invitations.isEmpty) const Text('No pending invitations.', style: TextStyle(color: Colors.white60))
            else ..._invitations.map((invitation) => Card(
              color: const Color(0xFF302047),
              child: ListTile(
                leading: const Icon(Icons.mail, color: Colors.amberAccent),
                title: Text('User ID: ${invitation['targetPublicId'] ?? '—'}'),
                subtitle: Text((invitation['agencyName'] ?? 'Chippi Party Agency').toString()),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      tooltip: 'Accept invitation',
                      onPressed: _loading ? null : () => _respond(
                        (invitation['invitationId'] ?? '').toString(), 'accept'),
                      icon: const Icon(Icons.check_circle, color: Colors.greenAccent),
                    ),
                    IconButton(
                      tooltip: 'Decline invitation',
                      onPressed: _loading ? null : () => _respond(
                        (invitation['invitationId'] ?? '').toString(), 'decline'),
                      icon: const Icon(Icons.cancel, color: Colors.redAccent),
                    ),
                  ],
                ),
              ),
            )),
          ],
        ),
      ),
      floatingActionButton: _loading ? const FloatingActionButton(
        onPressed: null, child: CircularProgressIndicator()) : null,
    );
  }
}

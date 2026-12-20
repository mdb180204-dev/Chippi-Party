import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import '../owner_platform_admin_screen.dart';
import '../role_financial_overview_screen.dart';
import '../coin_distribution_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _role = 'User';
  bool _loading = true;
  bool _banned = false;
  String _banReason = '';

  @override
  void initState() {
    super.initState();
    _loadRole();
  }

  Future<void> _loadRole() async {
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('getMyAccountStatus').call();
      if (!mounted) return;
      setState(() {
        _role = result.data['role']?.toString() ?? 'User';
        _banned = result.data['banned'] == true;
        _banReason = result.data['reason']?.toString() ?? '';
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('My Profile'), backgroundColor: const Color(0xFF24143B)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Center(child: CircleAvatar(
            radius: 46,
            backgroundColor: Color(0xFF4A2674),
            child: Icon(Icons.person, size: 52, color: Colors.white),
          )),
          const SizedBox(height: 14),
          const Center(child: Text('Chippi Party User',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold))),
          const SizedBox(height: 8),
          const Center(child: Text('Your public profile and account settings')),
          const SizedBox(height: 24),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (!_loading && _banned)
            Card(
              color: const Color(0xFF4A1728),
              child: ListTile(
                leading: const Icon(Icons.block, color: Colors.redAccent),
                title: const Text('Account restricted'),
                subtitle: Text(_banReason.isEmpty ? 'Contact support for assistance.' : _banReason),
              ),
            ),
          if (!_loading && ['manager', 'super admin', 'admin', 'bd', 'agency'].contains(_role.toLowerCase()))
            Card(
              color: const Color(0xFF2D1948),
              child: ListTile(
                leading: const Icon(Icons.account_tree, color: Colors.amber),
                title: const Text('Team Financial Overview'),
                subtitle: const Text('View USD and permitted team balances'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => const RoleFinancialOverviewScreen(),
                )),
              ),
            ),
          if (!_loading && ['owner', 'manager', 'super admin', 'seller'].contains(_role.toLowerCase()))
            Card(
              color: const Color(0xFF2D1948),
              child: ListTile(
                leading: const Icon(Icons.monetization_on, color: Colors.amber),
                title: const Text('CC Distribution'),
                subtitle: const Text('Transfer CC to permitted accounts'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => const CoinDistributionScreen(),
                )),
              ),
            ),
          if (!_loading && _role.toLowerCase() == 'owner')
            Card(
              color: const Color(0xFF2D1948),
              child: ListTile(
                leading: const Icon(Icons.admin_panel_settings, color: Colors.amber),
                title: const Text('Owner Platform Control'),
                subtitle: const Text('Roles, bans and account administration'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => const OwnerPlatformAdminScreen(),
                )),
              ),
            ),
          Card(
            color: const Color(0xFF2D1948),
            child: const ListTile(
              leading: Icon(Icons.settings),
              title: Text('Settings'),
              subtitle: Text('Profile editing and preferences'),
            ),
          ),
          Card(
            color: const Color(0xFF2D1948),
            child: const ListTile(
              leading: Icon(Icons.help_outline),
              title: Text('Help & Support'),
            ),
          ),
        ],
      ),
    );
  }
}

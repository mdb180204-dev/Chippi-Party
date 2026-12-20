import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class RoleFinancialOverviewScreen extends StatefulWidget {
  const RoleFinancialOverviewScreen({super.key});
  @override
  State<RoleFinancialOverviewScreen> createState() => _RoleFinancialOverviewScreenState();
}

class _RoleFinancialOverviewScreenState extends State<RoleFinancialOverviewScreen> {
  late Future<Map<String, dynamic>> _future;
  @override
  void initState() { super.initState(); _future = _load(); }
  Future<Map<String, dynamic>> _load() async {
    final result = await FirebaseFunctions.instanceFor(region: 'asia-south1').httpsCallable('getRoleScopedFinancialOverview').call();
    return Map<String, dynamic>.from(result.data as Map);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF120B24),
    appBar: AppBar(title: const Text('Team Financial Overview'), backgroundColor: const Color(0xFF24143B)),
    body: FutureBuilder<Map<String, dynamic>>(future: _future, builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
      if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load team overview: ${snapshot.error}', textAlign: TextAlign.center)));
      final data = snapshot.data ?? {};
      final accounts = (data['accounts'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (accounts.isEmpty) return const Center(child: Text('No accounts in your assigned team yet.'));
      return ListView(padding: const EdgeInsets.all(14), children: [
        Padding(padding: const EdgeInsets.all(8), child: Text('Your role: ${data['role']}', style: const TextStyle(fontWeight: FontWeight.bold))),
        ...accounts.map((account) => Card(color: const Color(0xFF2D1948), child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: Text('${account['name']}'),
          subtitle: Text('ID: ${account['userId']} • ${account['role']}'),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('\$ ${(account['usdBalance'] as num? ?? 0).toStringAsFixed(2)}'),
            if (account.containsKey('diamondBalance')) Text('💎 ${account['diamondBalance']}'),
          ]),
        ))),
      ]);
    }),
  );
}

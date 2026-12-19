import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class RankingScreen extends StatelessWidget {
  const RankingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final users = FirebaseFirestore.instance.collection('users');
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFF120B24),
        appBar: AppBar(
          title: const Text('Chippi Party Ranking'),
          backgroundColor: const Color(0xFF24143B),
          bottom: const TabBar(tabs: [Tab(text: 'Popular'), Tab(text: 'Level')]),
        ),
        body: TabBarView(children: [
          _list(users.orderBy('followerCount', descending: true).limit(50), 'followerCount'),
          _list(users.orderBy('level', descending: true).limit(50), 'level'),
        ]),
      ),
    );
  }

  Widget _list(Query<Map<String, dynamic>> query, String field) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Ranking unavailable.'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('No ranking data yet.'));
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final d = docs[index].data();
            final score = (d[field] as num?)?.toInt() ?? 0;
            return Card(
              color: const Color(0xFF302047),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: index < 3 ? Colors.amber : const Color(0xFF54258A),
                  child: Text('${index + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
                title: Text((d['name'] ?? 'Chippi Party User').toString()),
                subtitle: Text('ID: ${d['userId'] ?? '-'}'),
                trailing: Text('$score', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
              ),
            );
          },
        );
      },
    );
  }
}

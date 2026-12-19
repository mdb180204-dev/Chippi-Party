import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final query = FirebaseFirestore.instance.collection('events')
        .where('isPublished', isEqualTo: true)
        .orderBy('startsAt');
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Events & Rewards'), backgroundColor: const Color(0xFF24143B)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Events are temporarily unavailable.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No active events at the moment.', style: TextStyle(color: Colors.white70)));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final e = docs[index].data();
              final starts = e['startsAt'];
              final date = starts is Timestamp ? starts.toDate().toLocal().toString().substring(0, 16) : 'Date to be announced';
              return Card(
                color: const Color(0xFF302047),
                child: ListTile(
                  leading: const Icon(Icons.celebration, color: Colors.pinkAccent, size: 32),
                  title: Text((e['title'] ?? 'Chippi Party Event').toString()),
                  subtitle: Text('${e['description'] ?? ''}\n$date'),
                  isThreeLine: true,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

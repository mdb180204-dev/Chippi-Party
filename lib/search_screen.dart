
import 'package:flutter/material.dart';

class SearchScreen extends StatelessWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Search Chippi Party'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              decoration: InputDecoration(
                hintText: 'Search User ID, Name or Room...',
                prefixIcon: const Icon(
                  Icons.search,
                  color: Colors.pinkAccent,
                ),
                filled: true,
                fillColor: const Color(0xFF302047),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
            const SizedBox(height: 25),
            searchItem(Icons.person_search, 'Search Users'),
            searchItem(Icons.people, 'Find Friends'),
            searchItem(Icons.mic, 'Live Audio Rooms'),
            searchItem(Icons.videocam, 'Live Video Rooms'),
            searchItem(Icons.business, 'Search Agencies'),
          ],
        ),
      ),
    );
  }

  Widget searchItem(IconData icon, String title) {
    return Card(
      color: const Color(0xFF302047),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(
          icon,
          color: Colors.pinkAccent,
          size: 30,
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      ),
    );
  }
}

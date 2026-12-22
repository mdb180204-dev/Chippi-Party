import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class RewardedAvatar extends StatelessWidget {
  const RewardedAvatar({super.key, required this.uid, this.radius = 28, this.fallbackName});
  final String uid;
  final double radius;
  final String? fallbackName;

  @override
  Widget build(BuildContext context) {
    if (uid.isEmpty) return CircleAvatar(radius: radius, child: const Icon(Icons.person));
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() ?? {};
        final frameId = (data['activeFrameId'] ?? '').toString();
        final entryEffectId = (data['activeEntryEffectId'] ?? '').toString();
        final encoded = data['imageBase64'];
        ImageProvider? image;
        if (encoded is String && encoded.isNotEmpty) {
          try { image = MemoryImage(base64Decode(encoded)); } catch (_) {}
        }
        final fallback = (fallbackName ?? data['name'] ?? 'Chippi User').toString();
        final hue = frameId.isEmpty ? 0 : frameId.hashCode.abs() % 360;
        final ring = frameId.isEmpty
            ? Border.all(color: Colors.white24, width: 1.5)
            : Border.all(color: HSLColor.fromAHSL(1, hue.toDouble(), 0.78, 0.66).toColor(), width: 3.5);
        return TweenAnimationBuilder<double>(
          key: ValueKey('${uid}_${entryEffectId}'),
          tween: Tween<double>(begin: entryEffectId.isEmpty ? 1 : 0.55, end: 1),
          duration: const Duration(milliseconds: 850),
          curve: Curves.elasticOut,
          builder: (context, scale, child) => Transform.scale(
            scale: scale,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeInOut,
              width: radius * 2 + 8,
              height: radius * 2 + 8,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: ring,
                boxShadow: [
                  if (frameId.isNotEmpty) BoxShadow(color: HSLColor.fromAHSL(0.55, hue.toDouble(), 0.85, 0.62).toColor(), blurRadius: 12, spreadRadius: 1),
                  if (entryEffectId.isNotEmpty) const BoxShadow(color: Color(0xFFFFC857), blurRadius: 16, spreadRadius: 2),
                ],
              ),
              child: Stack(alignment: Alignment.center, children: [
                CircleAvatar(
                  radius: radius,
                  backgroundColor: const Color(0xFF4A2674),
                  backgroundImage: image,
                  child: image == null ? Text(
                    fallback.isEmpty ? '?' : fallback.characters.first.toUpperCase(),
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: radius * 0.8, color: Colors.white),
                  ) : null,
                ),
                if (entryEffectId.isNotEmpty)
                  Positioned(right: 0, top: 0, child: Icon(Icons.auto_awesome, size: radius * 0.42, color: const Color(0xFFFFD166))),
              ]),
            ),
          ),
        );
      },
    );
  }
}

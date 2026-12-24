import 'dart:convert';
import 'dart:math' as math;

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
              child: CustomPaint(
                painter: _FrameArtworkPainter(frameId: frameId, hue: hue.toDouble(), radius: radius),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Stack(alignment: Alignment.center, children: [
                    CircleAvatar(
                      radius: radius - 2,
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
            ),
          ),
        );
      },
    );
  }
}


class _FrameArtworkPainter extends CustomPainter {
  const _FrameArtworkPainter({required this.frameId, required this.hue, required this.radius});
  final String frameId;
  final double hue;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (frameId.isEmpty) return;
    final center = Offset(size.width / 2, size.height / 2);
    final outer = radius + 3;
    final color = HSLColor.fromAHSL(1, hue, 0.82, 0.68).toColor();
    final gold = Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..color = color;
    final inner = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.1..color = const Color(0xFFFFD98A);
    canvas.drawCircle(center, outer, gold);
    canvas.drawCircle(center, outer - 4, inner);
    final variant = frameId.hashCode.abs() % 3;
    if (variant == 0) {
      final dot = Paint()..color = const Color(0xFFFFD166);
      for (var i = 0; i < 8; i++) {
        final angle = i * 3.141592653589793 / 4;
        final point = Offset(center.dx + outer * 0.72 * _cos(angle), center.dy + outer * 0.72 * _sin(angle));
        canvas.drawCircle(point, radius * 0.075, dot);
      }
    } else if (variant == 1) {
      final sparkle = Paint()..color = color..style = PaintingStyle.fill;
      for (var i = 0; i < 4; i++) {
        final angle = i * 3.141592653589793 / 2 + 0.78539816339;
        final point = Offset(center.dx + outer * 0.86 * _cos(angle), center.dy + outer * 0.86 * _sin(angle));
        final path = Path()
          ..moveTo(point.dx, point.dy - radius * 0.16)
          ..lineTo(point.dx + radius * 0.08, point.dy)
          ..lineTo(point.dx, point.dy + radius * 0.16)
          ..lineTo(point.dx - radius * 0.08, point.dy)
          ..close();
        canvas.drawPath(path, sparkle);
      }
    } else {
      final petals = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2;
      for (var i = 0; i < 6; i++) {
        final angle = i * 3.141592653589793 / 3;
        final point = Offset(center.dx + outer * 0.82 * _cos(angle), center.dy + outer * 0.82 * _sin(angle));
        canvas.drawCircle(point, radius * 0.09, petals);
      }
    }
  }

  double _cos(double value) => math.cos(value);
  double _sin(double value) => math.sin(value);

  @override
  bool shouldRepaint(covariant _FrameArtworkPainter oldDelegate) =>
      oldDelegate.frameId != frameId || oldDelegate.hue != hue || oldDelegate.radius != radius;
}

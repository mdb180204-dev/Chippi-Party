import 'package:flutter/material.dart';

/// Colorful, selectable public identifier for the Chippi Party neon theme.
class ColorfulPublicId extends StatelessWidget {
  const ColorfulPublicId({
    super.key,
    required this.value,
    this.fontSize = 12,
    this.maxLines = 1,
  });

  final String value;
  final double fontSize;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : (value.length * fontSize * 0.75).clamp(40.0, 280.0);
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => const LinearGradient(
            colors: [
              Color(0xFF63E8FF),
              Color(0xFFB78CFF),
              Color(0xFFFF65C3),
              Color(0xFFFFD166),
            ],
          ).createShader(Rect.fromLTWH(0, 0, width.toDouble(), bounds.height)),
          child: SelectableText(
            value,
            maxLines: maxLines,
            style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.35,
            ),
          ),
        );
      },
    );
  }
}

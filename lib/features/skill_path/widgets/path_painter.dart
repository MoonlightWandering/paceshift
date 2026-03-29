import 'package:flutter/material.dart';

class SkillPathPainter extends CustomPainter {
  final int nodeCount;
  final int currentIndex;

  SkillPathPainter({required this.nodeCount, required this.currentIndex});

  @override
  void paint(Canvas canvas, Size size) {
    // The path line is drawn behind the nodes by the Column layout.
    // This painter draws connecting lines between alternating left/right nodes.
    if (nodeCount < 2) return;

    final nodeHeight = size.height / nodeCount;
    const nodeWidth = 200.0;
    final totalWidth = size.width;

    final paint = Paint()
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < nodeCount - 1; i++) {
      final isCurrentSegment = i < currentIndex;

      paint.color = isCurrentSegment
          ? const Color(0xFF4ECDC4).withValues(alpha: 0.4)
          : Colors.white.withValues(alpha: 0.08);

      final isLeft = i % 2 == 0;
      final nextIsLeft = (i + 1) % 2 == 0;

      // Center-y of current and next node
      final y1 = nodeHeight * i + nodeHeight / 2;
      final y2 = nodeHeight * (i + 1) + nodeHeight / 2;

      // Center-x of current and next node
      final x1 = isLeft ? nodeWidth / 2 : totalWidth - nodeWidth / 2;
      final x2 = nextIsLeft ? nodeWidth / 2 : totalWidth - nodeWidth / 2;

      final path = Path()
        ..moveTo(x1, y1)
        ..quadraticBezierTo((x1 + x2) / 2, (y1 + y2) / 2, x2, y2);

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant SkillPathPainter oldDelegate) {
    return oldDelegate.nodeCount != nodeCount ||
        oldDelegate.currentIndex != currentIndex;
  }
}

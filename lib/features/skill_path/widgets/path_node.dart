import 'package:flutter/material.dart';

class PathNode extends StatelessWidget {
  final String title;
  final bool isCompleted;
  final bool isCurrent;
  final int index;

  const PathNode({
    super.key,
    required this.title,
    required this.isCompleted,
    required this.isCurrent,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    final Color nodeColor;
    final double opacity;

    if (isCompleted) {
      nodeColor = const Color(0xFF4ECDC4);
      opacity = 1.0;
    } else if (isCurrent) {
      nodeColor = const Color(0xFF6C63FF);
      opacity = 1.0;
    } else {
      nodeColor = Colors.white24;
      opacity = 0.5;
    }

    // Offset alternate nodes for winding path effect
    final isLeft = index % 2 == 0;

    return Align(
      alignment: isLeft ? Alignment.centerLeft : Alignment.centerRight,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 200,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: nodeColor.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isCurrent ? nodeColor : nodeColor.withValues(alpha: 0.3),
            width: isCurrent ? 2 : 1,
          ),
          boxShadow: isCurrent
              ? [
                  BoxShadow(
                    color: nodeColor.withValues(alpha: 0.2),
                    blurRadius: 12,
                    spreadRadius: 2,
                  )
                ]
              : null,
        ),
        child: Opacity(
          opacity: opacity,
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: nodeColor.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: isCompleted
                    ? const Icon(Icons.check, color: Color(0xFF4ECDC4), size: 18)
                    : isCurrent
                        ? const Text('⚡', style: TextStyle(fontSize: 14))
                        : Text(
                            '${index + 1}',
                            style: TextStyle(
                              color: nodeColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: isCompleted || isCurrent
                        ? Colors.white
                        : Colors.white54,
                    fontWeight:
                        isCurrent ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

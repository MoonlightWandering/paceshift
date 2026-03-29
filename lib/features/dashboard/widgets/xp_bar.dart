import 'package:flutter/material.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';

class XPBar extends StatelessWidget {
  final int total;
  final int thisWeek;

  const XPBar({super.key, required this.total, required this.thisWeek});

  int get _level => (total / 100).floor() + 1;
  double get _progress => (total % 100) / 100.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF6C63FF).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF6C63FF).withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('⚡', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 6),
              Text(
                'Level $_level',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF6C63FF),
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              Text(
                '$total XP',
                style: const TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearPercentIndicator(
            padding: EdgeInsets.zero,
            lineHeight: 6,
            percent: _progress.clamp(0.0, 1.0),
            backgroundColor: Colors.white.withValues(alpha: 0.1),
            progressColor: const Color(0xFF6C63FF),
            barRadius: const Radius.circular(3),
            animation: true,
            animationDuration: 600,
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

class StreakWidget extends StatelessWidget {
  final int current;
  final int freezeCount;

  const StreakWidget({
    super.key,
    required this.current,
    this.freezeCount = 0,
  });

  String get _flameEmoji {
    if (current >= 30) return '💠'; // Supernova
    if (current >= 15) return '🔥'; // Blazing
    if (current >= 8) return '🔥'; // Bonfire
    if (current >= 4) return '🕯️'; // Campfire-ish
    return '🕯️'; // Candle
  }

  Color get _flameColor {
    if (current >= 30) return const Color(0xFF00D2FF);
    if (current >= 15) return const Color(0xFFFF6B35);
    if (current >= 8) return const Color(0xFFFF9800);
    if (current >= 4) return const Color(0xFFFFB74D);
    return const Color(0xFFFFCC80);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_flameColor.withValues(alpha: 0.15), Colors.transparent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _flameColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(_flameEmoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 6),
              Text(
                '$current day streak',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _flameColor,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          if (freezeCount > 0) ...[
            const SizedBox(height: 4),
            Text(
              '🧊 $freezeCount freeze${freezeCount == 1 ? '' : 's'} left',
              style: const TextStyle(fontSize: 11, color: Colors.white38),
            ),
          ],
        ],
      ),
    );
  }
}

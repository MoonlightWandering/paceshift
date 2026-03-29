import 'package:flutter/material.dart';
import 'package:paceshift/models/character_model.dart';
import 'package:paceshift/app/theme.dart';

class CharacterCard extends StatelessWidget {
  final GameCharacter character;
  final bool isSelected;
  final VoidCallback onTap;

  const CharacterCard({
    super.key,
    required this.character,
    required this.isSelected,
    required this.onTap,
  });

  static const _descriptions = {
    CharacterId.coachKaze:
        'Anime mentor. Hype-driven. Treats your course like a training arc. 🔥',
    CharacterId.chillChad:
        'Zero pressure. Uses internet slang. Makes learning feel ez. 😎',
    CharacterId.professorStern:
        'Strict academic. Dry wit. Genuinely celebrates real wins. 📎',
    CharacterId.luna:
        'Big sister energy. Celebrates small wins. Never guilt-trips. 💛',
  };

  static const _emojis = {
    CharacterId.coachKaze: '⚡',
    CharacterId.chillChad: '🏖️',
    CharacterId.professorStern: '🎓',
    CharacterId.luna: '🌙',
  };

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.characterAccent(characterIdToString(character.id));

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? accent.withValues(alpha: 0.15) : const Color(0xFF1E1E2A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? accent : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(28),
              ),
              alignment: Alignment.center,
              child: Text(
                _emojis[character.id] ?? '🤖',
                style: const TextStyle(fontSize: 28),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    character.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isSelected ? accent : Colors.white,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _descriptions[character.id] ?? '',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white60,
                        ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle, color: accent, size: 24),
          ],
        ),
      ),
    );
  }
}

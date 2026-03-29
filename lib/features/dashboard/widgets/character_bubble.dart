import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:paceshift/models/character_model.dart';
import 'package:paceshift/models/user_model.dart';
import 'package:paceshift/app/theme.dart';
import 'package:paceshift/providers/engagement_provider.dart';
import 'package:paceshift/providers/schedule_provider.dart';
import 'package:paceshift/providers/user_session_provider.dart';
import 'package:paceshift/services/api_service.dart';

class CharacterBubble extends ConsumerStatefulWidget {
  const CharacterBubble({super.key});

  @override
  ConsumerState<CharacterBubble> createState() => _CharacterBubbleState();
}

class _CharacterBubbleState extends ConsumerState<CharacterBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  bool _showTooltip = false;
  String _tipText = '';
  bool _loadingTip = false;

  static const _emojis = {
    CharacterId.coachKaze: '⚡',
    CharacterId.chillChad: '🏖️',
    CharacterId.professorStern: '🎓',
    CharacterId.luna: '🌙',
  };

  static const _fallbackMessages = {
    UserState.onTrack: {
      CharacterId.coachKaze: "YOUR POWER LEVEL IS RISING! Keep going! 🔥",
      CharacterId.chillChad: "vibes are immaculate rn, no cap 😎",
      CharacterId.professorStern:
          "Satisfactory progress. Don't let it go to your head. 📎",
      CharacterId.luna: "You're doing amazing! I'm so proud of you 💛",
    },
    UserState.slipping: {
      CharacterId.coachKaze:
          "The training arc isn't over yet! GET BACK UP! 🔥",
      CharacterId.chillChad:
          "hey no stress, we can pick it back up ez 🤙",
      CharacterId.professorStern:
          "I notice a certain... decline in attendance. 📎",
      CharacterId.luna:
          "Life gets busy, I get it. One small step is enough ✨",
    },
    UserState.disengaged: {
      CharacterId.coachKaze: "I'll be here when you're ready to train. 🔥",
      CharacterId.chillChad: "whenever you're ready, no rush king 🤙",
      CharacterId.professorStern:
          "Your desk has gathered considerable dust. 📎",
      CharacterId.luna:
          "I miss you! Take your time, but know I'm here 💛",
    },
    UserState.returning: {
      CharacterId.coachKaze: "THE COMEBACK ARC BEGINS NOW!! 🔥🔥🔥",
      CharacterId.chillChad: "ayyy you're back! let's gooo ez 😎",
      CharacterId.professorStern:
          "Ah, you've returned. How... unexpected. Welcome back. 📎",
      CharacterId.luna:
          "You came back!! I'm so happy to see you! ✨💛",
    },
  };

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _onTap() async {
    final selectedCharacter = ref.read(selectedCharacterProvider);
    final userState = ref.read(userStateProvider);

    if (_showTooltip) {
      setState(() => _showTooltip = false);
      return;
    }

    // Try to get an LLM-generated tip from the backend
    final session = ref.read(userSessionProvider);
    if (session != null && !_loadingTip) {
      setState(() {
        _loadingTip = true;
        _showTooltip = true;
        _tipText = '...';
      });
      try {
        final api = ApiService();
        final data = await api.getCharacterTip(session.uid);
        final tip = data['tip'] as String?;
        if (tip != null && tip.isNotEmpty && mounted) {
          setState(() => _tipText = tip);
        } else {
          _useFallback(selectedCharacter, userState);
        }
      } catch (_) {
        _useFallback(selectedCharacter, userState);
      } finally {
        if (mounted) setState(() => _loadingTip = false);
      }
    } else {
      _useFallback(selectedCharacter, userState);
      setState(() => _showTooltip = true);
    }

    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) setState(() => _showTooltip = false);
    });
  }

  void _useFallback(CharacterId character, UserState state) {
    final messages = _fallbackMessages[state] ?? _fallbackMessages[UserState.onTrack]!;
    if (mounted) {
      setState(() => _tipText = messages[character] ?? "Keep going! 💪");
    }
  }

  @override
  Widget build(BuildContext context) {
    final characterId = ref.watch(selectedCharacterProvider);
    final accent = AppTheme.characterAccent(characterIdToString(characterId));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Tooltip bubble
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: _showTooltip
              ? Container(
                  key: const ValueKey('tooltip'),
                  constraints: const BoxConstraints(maxWidth: 220),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2A),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: accent.withValues(alpha: 0.3)),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.1),
                        blurRadius: 12,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Text(
                    _tipText,
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('empty')),
        ),

        // Character avatar button
        GestureDetector(
          onTap: _onTap,
          child: AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              final scale = 1.0 + (_pulseController.value * 0.05);
              return Transform.scale(scale: scale, child: child);
            },
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [accent, accent.withValues(alpha: 0.7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.3),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                _emojis[characterId] ?? '🤖',
                style: const TextStyle(fontSize: 28),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

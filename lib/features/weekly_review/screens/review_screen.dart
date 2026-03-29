import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:paceshift/models/character_model.dart';
import 'package:paceshift/providers/engagement_provider.dart';
import 'package:paceshift/providers/user_session_provider.dart';
import 'package:paceshift/services/api_service.dart';
import 'package:paceshift/app/theme.dart';

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  bool _isLoading = true;
  Map<String, dynamic> _insights = {};
  String _characterCommentary = '';

  static const _emojis = {
    CharacterId.coachKaze: '⚡',
    CharacterId.chillChad: '🏖️',
    CharacterId.professorStern: '🎓',
    CharacterId.luna: '🌙',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = ref.read(userSessionProvider);
    if (session == null) return;

    try {
      final api = ApiService();
      final data = await api.getWeeklyInsights(session.uid,
          courseId: session.courseId);
      _insights = data;

      // Get character commentary
      try {
        final tipData = await api.getCharacterTip(session.uid,
            topic: 'weekly review of study progress');
        _characterCommentary = tipData['tip'] as String? ?? '';
      } catch (_) {}
    } catch (_) {}

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final characterId = ref.watch(selectedCharacterProvider);
    final accent = AppTheme.characterAccent(characterIdToString(characterId));

    final completionRate = (_insights['completion_rate'] as num?)?.toDouble() ?? 0.0;
    final bestDay = _insights['best_day'] as String? ?? '—';
    final bestTime = _insights['best_time'] as String?;
    final avgMins = (_insights['avg_session_mins'] as num?)?.toInt() ?? 0;
    final completedCount = (_insights['completed_tasks'] as num?)?.toInt() ?? 0;
    final totalCount = (_insights['total_tasks'] as num?)?.toInt() ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your Week in Review'),
        leading: const BackButton(),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Character commentary card
                  if (_characterCommentary.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            accent.withValues(alpha: 0.15),
                            accent.withValues(alpha: 0.05),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: accent.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                _emojis[characterId] ?? '🤖',
                                style: const TextStyle(fontSize: 24),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                characterIdToString(characterId)
                                    .replaceAll('_', ' ')
                                    .split(' ')
                                    .map((w) =>
                                        w[0].toUpperCase() + w.substring(1))
                                    .join(' '),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: accent,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'says:',
                                style: TextStyle(
                                  color: accent.withValues(alpha: 0.6),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _characterCommentary,
                            style: const TextStyle(
                              fontSize: 15,
                              color: Colors.white70,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Completion ring
                  Center(
                    child: SizedBox(
                      width: 160,
                      height: 160,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 160,
                            height: 160,
                            child: CircularProgressIndicator(
                              value: completionRate.clamp(0.0, 1.0),
                              strokeWidth: 12,
                              backgroundColor: Colors.white.withValues(alpha: 0.08),
                              color: completionRate >= 0.8
                                  ? const Color(0xFF4ECDC4)
                                  : completionRate >= 0.5
                                      ? const Color(0xFFFFD93D)
                                      : const Color(0xFFFF6B6B),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${(completionRate * 100).round()}%',
                                style: const TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '$completedCount / $totalCount tasks',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.white54,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Stats grid
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          icon: '📅',
                          title: 'Best Day',
                          value: bestDay,
                          color: const Color(0xFF6C63FF),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          icon: '🕐',
                          title: 'Best Time',
                          value: bestTime ?? '—',
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          icon: '⏱️',
                          title: 'Avg Session',
                          value: '${avgMins}m',
                          color: const Color(0xFF4ECDC4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          icon: '✅',
                          title: 'Completed',
                          value: '$completedCount tasks',
                          color: const Color(0xFFFFD93D),
                        ),
                      ),
                    ],
                  ),

                  // Overestimation warning
                  if ((_insights['overestimation_score'] as num?)
                          ?.toDouble() !=
                      null &&
                      (_insights['overestimation_score'] as num).toDouble() >
                          0.4) ...[
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B6B).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFFFF6B6B).withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        children: [
                          Text('⚠️', style: TextStyle(fontSize: 20)),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'You may be overcommitting. Consider reducing your weekly hours for a more sustainable pace.',
                              style: TextStyle(
                                  color: Colors.white60, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String icon;
  final String title;
  final String value;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(icon, style: const TextStyle(fontSize: 20)),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(fontSize: 12, color: Colors.white38),
          ),
        ],
      ),
    );
  }
}

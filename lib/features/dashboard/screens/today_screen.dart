import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:confetti/confetti.dart';
import 'package:go_router/go_router.dart';
import 'package:paceshift/models/task_model.dart';
import 'package:paceshift/models/user_model.dart';
import 'package:paceshift/providers/schedule_provider.dart';
import 'package:paceshift/providers/user_session_provider.dart';
import 'package:paceshift/providers/xp_provider.dart';
import 'package:paceshift/providers/streak_provider.dart';
import 'package:paceshift/features/dashboard/widgets/task_card.dart';
import 'package:paceshift/features/dashboard/widgets/streak_widget.dart';
import 'package:paceshift/features/dashboard/widgets/xp_bar.dart';
import 'package:paceshift/features/dashboard/widgets/character_bubble.dart';
import 'package:paceshift/services/api_service.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  late final ConfettiController _confettiController;
  List<StudyTask> _tasks = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _confettiController =
        ConfettiController(duration: const Duration(seconds: 2));
    _loadData();
  }

  Future<void> _loadData() async {
    final session = ref.read(userSessionProvider);
    if (session == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = ApiService();

      // Load today's tasks
      final taskData =
          await api.getTodayTasks(session.uid, courseId: session.courseId);
      final taskList = taskData['tasks'] as List<dynamic>? ?? [];
      _tasks = taskList
          .map(
              (e) => StudyTask.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      // Load XP
      try {
        final xpData = await api.getXP(session.uid);
        ref.read(xpProvider.notifier).setXP(
              (xpData['total'] as num?)?.toInt() ?? 0,
              (xpData['this_week'] as num?)?.toInt() ?? 0,
            );
      } catch (_) {}

      // Load streak
      try {
        final streakData = await api.getStreak(session.uid);
        ref.read(streakProvider.notifier).setStreak(
              (streakData['current'] as num?)?.toInt() ?? 0,
              (streakData['longest'] as num?)?.toInt() ?? 0,
              (streakData['freeze_count'] as num?)?.toInt() ?? 0,
            );
      } catch (_) {}

      // Load user state
      try {
        final stateData = await api.getUserState(session.uid);
        final stateStr = stateData['current_state'] as String? ?? 'ON_TRACK';
        ref.read(userStateProvider.notifier).state =
            userStateFromString(stateStr);
      } catch (_) {}

      // Send app_opened event
      try {
        await api.sendEvent(uid: session.uid, eventType: 'app_opened');
      } catch (_) {}
    } catch (e) {
      _error = 'Could not load tasks. Is the backend running?';
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _onComplete(StudyTask task) async {
    HapticFeedback.mediumImpact();
    setState(() => task.status = TaskStatus.completed);
    ref.read(xpProvider.notifier).addXP(10);
    _confettiController.play();

    final session = ref.read(userSessionProvider);
    if (session != null) {
      try {
        final api = ApiService();
        await api.sendEvent(
          uid: session.uid,
          eventType: 'task_completed',
          taskId: task.id,
          courseId: session.courseId,
          metadata: {'module_id': task.moduleId},
        );
      } catch (_) {}
    }
  }

  Future<void> _onSkip(StudyTask task) async {
    HapticFeedback.lightImpact();
    setState(() => task.status = TaskStatus.skipped);

    final session = ref.read(userSessionProvider);
    if (session != null) {
      try {
        final api = ApiService();
        await api.sendEvent(
          uid: session.uid,
          eventType: 'task_skipped',
          taskId: task.id,
          courseId: session.courseId,
          metadata: {'module_id': task.moduleId},
        );
      } catch (_) {}
    }
  }

  int get _completedCount =>
      _tasks.where((t) => t.status == TaskStatus.completed).length;

  int get _totalMinutes => _tasks
      .where((t) => t.status == TaskStatus.pending)
      .fold(0, (sum, t) => sum + t.estimatedMinutes);

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final xp = ref.watch(xpProvider);
    final streak = ref.watch(streakProvider);

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!,
                                style: const TextStyle(color: Colors.white54),
                                textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _loadData,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        color: const Color(0xFF6C63FF),
                        child: CustomScrollView(
              slivers: [
                // ── Header ──────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Today',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.route_rounded),
                                  onPressed: () => context.push('/skill-path'),
                                  tooltip: 'Skill Path',
                                ),
                                IconButton(
                                  icon: const Icon(Icons.leaderboard_rounded),
                                  onPressed: () =>
                                      context.push('/leaderboard'),
                                  tooltip: 'Leaderboard',
                                ),
                                IconButton(
                                  icon: const Icon(Icons.bar_chart_rounded),
                                  onPressed: () =>
                                      context.push('/weekly-review'),
                                  tooltip: 'Weekly Review',
                                ),
                                IconButton(
                                  icon: const Icon(Icons.settings_rounded),
                                  onPressed: () => context.push('/settings'),
                                  tooltip: 'Settings',
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$_completedCount/${_tasks.length} tasks · $_totalMinutes min left',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Streak & XP row ─────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: StreakWidget(
                            current: streak.current,
                            freezeCount: streak.freezeCount,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: XPBar(total: xp.total, thisWeek: xp.thisWeek)),
                      ],
                    ),
                  ),
                ),

                // ── Task list ───────────────────────────
                if (_tasks.isNotEmpty && _tasks.any((t) => t.status == TaskStatus.pending))
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.swipe, size: 14, color: Colors.white24),
                          SizedBox(width: 6),
                          Text(
                            'Tap a task or swipe right ✓ / left ✗',
                            style: TextStyle(fontSize: 12, color: Colors.white24),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (_tasks.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          'No tasks scheduled for today.\nUpload a syllabus to get started!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white38, fontSize: 15),
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final task = _tasks[index];
                        return TaskCard(
                          task: task,
                          onComplete: () => _onComplete(task),
                          onSkip: () => _onSkip(task),
                        );
                      },
                      childCount: _tasks.length,
                    ),
                  ),
                ),

                // Bottom padding for character bubble
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
          ),
          ),

          // ── Confetti overlay ──────────────────────────
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirection: pi / 2,
              maxBlastForce: 5,
              minBlastForce: 2,
              emissionFrequency: 0.05,
              numberOfParticles: 25,
              gravity: 0.2,
              colors: const [
                Color(0xFF6C63FF),
                Color(0xFFFF6B35),
                Color(0xFF4ECDC4),
                Color(0xFFFFD93D),
              ],
            ),
          ),

          // ── Character bubble ──────────────────────────
          const Positioned(
            bottom: 24,
            right: 24,
            child: CharacterBubble(),
          ),
        ],
      ),
    );
  }
}

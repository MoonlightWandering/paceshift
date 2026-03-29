import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:paceshift/models/achievement_model.dart';
import 'package:paceshift/providers/user_session_provider.dart';
import 'package:paceshift/services/api_service.dart';

class BadgesScreen extends ConsumerStatefulWidget {
  const BadgesScreen({super.key});

  @override
  ConsumerState<BadgesScreen> createState() => _BadgesScreenState();
}

class _BadgesScreenState extends ConsumerState<BadgesScreen> {
  Set<String> _earned = {};
  bool _isLoading = true;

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
      final data = await api.getAchievements(session.uid);
      final achievements = data['achievements'] as List<dynamic>? ?? [];
      _earned = achievements
          .map((a) => a['id'] as String? ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Achievements'),
        leading: const BackButton(),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 1.1,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: allAchievements.length,
        itemBuilder: (context, index) {
          final badge = allAchievements[index];
          final isEarned = _earned.contains(badge.id);

          return Container(
            decoration: BoxDecoration(
              color: isEarned
                  ? const Color(0xFFFFD93D).withValues(alpha: 0.1)
                  : const Color(0xFF1E1E2A),
              borderRadius: BorderRadius.circular(16),
              border: isEarned
                  ? Border.all(
                      color: const Color(0xFFFFD93D).withValues(alpha: 0.3))
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  badge.icon,
                  style: TextStyle(
                    fontSize: 40,
                    color: isEarned ? null : Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  badge.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: isEarned ? Colors.white : Colors.white38,
                  ),
                ),
                if (!isEarned)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Locked',
                      style: TextStyle(fontSize: 11, color: Colors.white24),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

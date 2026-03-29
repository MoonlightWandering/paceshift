import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:paceshift/services/api_service.dart';

class _LeagueMember {
  final String name;
  final int xp;
  final int rank;
  const _LeagueMember(this.name, this.xp, this.rank);
}

class LeagueScreen extends ConsumerStatefulWidget {
  const LeagueScreen({super.key});

  @override
  ConsumerState<LeagueScreen> createState() => _LeagueScreenState();
}

class _LeagueScreenState extends ConsumerState<LeagueScreen> {
  List<_LeagueMember> _members = [];
  String _leagueName = 'Bronze League';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final api = ApiService();
      final data = await api.getLeaderboard('bronze');
      final league = data['league'] as String? ?? 'bronze';
      _leagueName =
          '${league[0].toUpperCase()}${league.substring(1)} League';
      final members = data['members'] as List<dynamic>? ?? [];
      _members = members
          .map((m) => _LeagueMember(
                m['display_name'] as String? ?? 'Anonymous',
                (m['xp_this_week'] as num?)?.toInt() ?? 0,
                (m['rank'] as num?)?.toInt() ?? 0,
              ))
          .toList();
    } catch (_) {
      // leave empty
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Leaderboard'),
        leading: const BackButton(),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          // League tier header
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFD700), Color(0xFFFF8C00)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('🏆', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Column(
                  children: [
                    Text(
                      _leagueName,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                    ),
                    const Text(
                      'Resets Monday',
                      style: TextStyle(color: Colors.black54, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Leaderboard list
          Expanded(
            child: _members.isEmpty
                ? const Center(
                    child: Text('No leaderboard data yet.',
                        style: TextStyle(color: Colors.white38)))
                : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _members.length,
              itemBuilder: (context, index) {
                final member = _members[index];
                final isUser = member.name == 'You';
                final isTop3 = index < 3;

                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: isUser
                        ? const Color(0xFF6C63FF).withValues(alpha: 0.15)
                        : const Color(0xFF1E1E2A),
                    borderRadius: BorderRadius.circular(12),
                    border: isUser
                        ? Border.all(
                            color:
                                const Color(0xFF6C63FF).withValues(alpha: 0.4))
                        : null,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 32,
                        child: Text(
                          isTop3
                              ? ['🥇', '🥈', '🥉'][index]
                              : '${member.rank}',
                          style: TextStyle(
                            fontSize: isTop3 ? 20 : 14,
                            fontWeight: FontWeight.bold,
                            color: isTop3 ? null : Colors.white54,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          member.name,
                          style: TextStyle(
                            fontWeight:
                                isUser ? FontWeight.bold : FontWeight.normal,
                            color: isUser
                                ? const Color(0xFF6C63FF)
                                : Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        '${member.xp} XP',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isTop3
                              ? const Color(0xFFFFD700)
                              : Colors.white54,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:paceshift/features/auth/screens/login_screen.dart';
import 'package:paceshift/features/dashboard/screens/today_screen.dart';
import 'package:paceshift/features/onboarding/screens/upload_syllabus_screen.dart';
import 'package:paceshift/features/onboarding/screens/set_goals_screen.dart';
import 'package:paceshift/features/onboarding/screens/pick_character_screen.dart';
import 'package:paceshift/features/skill_path/screens/path_screen.dart';
import 'package:paceshift/features/leaderboard/screens/league_screen.dart';
import 'package:paceshift/features/achievements/screens/badges_screen.dart';
import 'package:paceshift/features/settings/screens/settings_screen.dart';
import 'package:paceshift/features/weekly_review/screens/review_screen.dart';
import 'package:paceshift/providers/user_session_provider.dart';

final appRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (context, state) => const _SplashScreen(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/onboarding/upload',
      builder: (context, state) => const UploadSyllabusScreen(),
    ),
    GoRoute(
      path: '/onboarding/character',
      builder: (context, state) => const PickCharacterScreen(),
    ),
    GoRoute(
      path: '/onboarding/goals',
      builder: (context, state) => const SetGoalsScreen(),
    ),
    GoRoute(
      path: '/dashboard',
      builder: (context, state) => const TodayScreen(),
    ),
    GoRoute(
      path: '/skill-path',
      builder: (context, state) => const PathScreen(),
    ),
    GoRoute(
      path: '/leaderboard',
      builder: (context, state) => const LeagueScreen(),
    ),
    GoRoute(
      path: '/achievements',
      builder: (context, state) => const BadgesScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/weekly-review',
      builder: (context, state) => const ReviewScreen(),
    ),
  ],
);

/// Checks for a persisted session and redirects accordingly.
class _SplashScreen extends ConsumerStatefulWidget {
  const _SplashScreen();

  @override
  ConsumerState<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<_SplashScreen> {
  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final restored = await ref.read(userSessionProvider.notifier).restore();
    if (!mounted) return;

    if (restored) {
      final session = ref.read(userSessionProvider);
      if (session?.courseId != null) {
        context.go('/dashboard');
      } else {
        context.go('/onboarding/upload');
      }
    } else {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

class StreakState {
  final int current;
  final int longest;
  final int freezeCount;

  const StreakState({
    this.current = 0,
    this.longest = 0,
    this.freezeCount = 0,
  });

  StreakState copyWith({int? current, int? longest, int? freezeCount}) {
    return StreakState(
      current: current ?? this.current,
      longest: longest ?? this.longest,
      freezeCount: freezeCount ?? this.freezeCount,
    );
  }
}

final streakProvider = StateNotifierProvider<StreakNotifier, StreakState>(
  (ref) => StreakNotifier(),
);

class StreakNotifier extends StateNotifier<StreakState> {
  StreakNotifier() : super(const StreakState());

  void setStreak(int current, int longest, int freezeCount) {
    state = StreakState(
      current: current,
      longest: longest,
      freezeCount: freezeCount,
    );
  }

  void incrementStreak() {
    final newCurrent = state.current + 1;
    state = state.copyWith(
      current: newCurrent,
      longest: newCurrent > state.longest ? newCurrent : state.longest,
    );
  }
}

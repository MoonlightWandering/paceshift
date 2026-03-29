import 'package:flutter_riverpod/flutter_riverpod.dart';

class XPState {
  final int total;
  final int thisWeek;

  const XPState({this.total = 0, this.thisWeek = 0});

  XPState copyWith({int? total, int? thisWeek}) {
    return XPState(
      total: total ?? this.total,
      thisWeek: thisWeek ?? this.thisWeek,
    );
  }
}

final xpProvider = StateNotifierProvider<XPNotifier, XPState>(
  (ref) => XPNotifier(),
);

class XPNotifier extends StateNotifier<XPState> {
  XPNotifier() : super(const XPState());

  void setXP(int total, int thisWeek) {
    state = XPState(total: total, thisWeek: thisWeek);
  }

  void addXP(int amount) {
    state = state.copyWith(
      total: state.total + amount,
      thisWeek: state.thisWeek + amount,
    );
  }
}

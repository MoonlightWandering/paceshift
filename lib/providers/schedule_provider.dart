import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:paceshift/models/task_model.dart';
import 'package:paceshift/models/user_model.dart';
import 'package:paceshift/services/api_service.dart';

final apiServiceProvider = Provider<ApiService>((ref) => ApiService());

// ── Today's Tasks ──────────────────────────────────────────
final todayTasksProvider =
    AsyncNotifierProvider<TodayTasksNotifier, List<StudyTask>>(
  TodayTasksNotifier.new,
);

class TodayTasksNotifier extends AsyncNotifier<List<StudyTask>> {
  @override
  Future<List<StudyTask>> build() async {
    return [];
  }

  Future<void> loadTasks(String uid, {String? courseId}) async {
    state = const AsyncLoading();
    try {
      final api = ref.read(apiServiceProvider);
      final data = await api.getTodayTasks(uid, courseId: courseId);
      final tasks = (data['tasks'] as List<dynamic>)
          .map((e) => StudyTask.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      state = AsyncData(tasks);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> completeTask(String uid, StudyTask task) async {
    final api = ref.read(apiServiceProvider);
    await api.sendEvent(
      uid: uid,
      eventType: 'task_completed',
      taskId: task.id,
      courseId: null,
    );
    task.status = TaskStatus.completed;
    state = AsyncData([...state.value ?? []]);
  }

  Future<void> skipTask(String uid, StudyTask task) async {
    final api = ref.read(apiServiceProvider);
    await api.sendEvent(
      uid: uid,
      eventType: 'task_skipped',
      taskId: task.id,
      courseId: null,
    );
    task.status = TaskStatus.skipped;
    state = AsyncData([...state.value ?? []]);
  }
}

// ── User State ─────────────────────────────────────────────
final userStateProvider =
    StateProvider<UserState>((ref) => UserState.onTrack);

// ── Character Message ──────────────────────────────────────
final characterMessageProvider = FutureProvider.family<String, String>(
  (ref, uid) async {
    final api = ref.read(apiServiceProvider);
    try {
      final data = await api.getCharacterTip(uid);
      return data['tip'] as String? ?? "Let's get studying! 🔥";
    } catch (_) {
      return "Ready when you are! 💪";
    }
  },
);

import 'package:hive_flutter/hive_flutter.dart';
import 'package:paceshift/models/task_model.dart';

class LocalCacheService {
  static const String _tasksBox = 'today_tasks';
  static const String _prefsBox = 'user_prefs';

  Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(_tasksBox);
    await Hive.openBox(_prefsBox);
  }

  // ── Today's tasks cache ──────────────────────────────
  Future<void> cacheTodayTasks(List<StudyTask> tasks) async {
    final box = Hive.box(_tasksBox);
    await box.clear();
    for (final task in tasks) {
      await box.put(task.id, task.toJson());
    }
  }

  List<StudyTask> getCachedTasks() {
    final box = Hive.box(_tasksBox);
    return box.values
        .map((e) => StudyTask.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  // ── User prefs ───────────────────────────────────────
  Future<void> setString(String key, String value) async {
    final box = Hive.box(_prefsBox);
    await box.put(key, value);
  }

  String? getString(String key) {
    final box = Hive.box(_prefsBox);
    return box.get(key) as String?;
  }

  Future<void> setInt(String key, int value) async {
    final box = Hive.box(_prefsBox);
    await box.put(key, value);
  }

  int getInt(String key, {int defaultValue = 0}) {
    final box = Hive.box(_prefsBox);
    return box.get(key, defaultValue: defaultValue) as int;
  }
}

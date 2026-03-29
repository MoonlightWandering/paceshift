import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserSession {
  final String uid;
  final String name;
  final String email;
  final String? courseId;

  const UserSession({
    required this.uid,
    required this.name,
    this.email = '',
    this.courseId,
  });

  UserSession copyWith({String? uid, String? name, String? email, String? courseId}) {
    return UserSession(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      courseId: courseId ?? this.courseId,
    );
  }
}

class UserSessionNotifier extends StateNotifier<UserSession?> {
  UserSessionNotifier() : super(null);

  /// Restore session from SharedPreferences. Returns true if a session existed.
  Future<bool> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = prefs.getString('session_uid');
    final name = prefs.getString('session_name');
    if (uid != null && name != null) {
      state = UserSession(
        uid: uid,
        name: name,
        email: prefs.getString('session_email') ?? '',
        courseId: prefs.getString('session_course_id'),
      );
      return true;
    }
    return false;
  }

  Future<void> login(String uid, String name, {String email = ''}) async {
    state = UserSession(uid: uid, name: name, email: email);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('session_uid', uid);
    await prefs.setString('session_name', name);
    await prefs.setString('session_email', email);
  }

  Future<void> setCourseId(String courseId) async {
    if (state != null) {
      state = state!.copyWith(courseId: courseId);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('session_course_id', courseId);
    }
  }

  Future<void> logout() async {
    state = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('session_uid');
    await prefs.remove('session_name');
    await prefs.remove('session_email');
    await prefs.remove('session_course_id');
  }
}

final userSessionProvider =
    StateNotifierProvider<UserSessionNotifier, UserSession?>(
  (ref) => UserSessionNotifier(),
);

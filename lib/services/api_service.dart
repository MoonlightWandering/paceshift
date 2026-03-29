import 'package:dio/dio.dart';

class ApiService {
  static const String _baseUrl = 'http://10.152.159.116:8000';

  late final Dio _dio;

  ApiService() {
    _dio = Dio(BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Content-Type': 'application/json'},
    ));
  }

  // ── Auth ─────────────────────────────────────────────
  Future<Map<String, dynamic>> register({
    required String uid,
    required String name,
    required String email,
    String timezone = 'UTC',
  }) async {
    final resp = await _dio.post('/api/auth/register', data: {
      'uid': uid,
      'name': name,
      'email': email,
      'timezone': timezone,
    });
    return resp.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> login(String uid) async {
    final resp = await _dio.post('/api/auth/login', data: {'uid': uid});
    return resp.data as Map<String, dynamic>;
  }

  // ── Course ───────────────────────────────────────────
  Future<Map<String, dynamic>> uploadCourse({
    required String uid,
    String? sourceUrl,
    String? rawText,
  }) async {
    final resp = await _dio.post('/api/schedule/upload', data: {
      'uid': uid,
      'source_url': sourceUrl,
      'raw_text': rawText,
    });
    return resp.data as Map<String, dynamic>;
  }

  // ── Schedule ─────────────────────────────────────────
  Future<Map<String, dynamic>> generateSchedule({
    required String uid,
    required String courseId,
    double weeklyHours = 10.0,
    String? goalDate,
  }) async {
    final resp = await _dio.post('/api/schedule/generate', data: {
      'uid': uid,
      'course_id': courseId,
      'weekly_hours': weeklyHours,
      'goal_date': goalDate,
    });
    return resp.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getTodayTasks(String uid,
      {String? courseId}) async {
    final params = <String, dynamic>{};
    if (courseId != null) params['course_id'] = courseId;
    final resp = await _dio.get('/api/schedule/today/$uid',
        queryParameters: params);
    return resp.data as Map<String, dynamic>;
  }

  // ── Orchestrator ─────────────────────────────────────
  Future<Map<String, dynamic>> sendEvent({
    required String uid,
    required String eventType,
    String? courseId,
    String? taskId,
    Map<String, dynamic>? metadata,
  }) async {
    final resp = await _dio.post('/api/orchestrator/event', data: {
      'uid': uid,
      'event_type': eventType,
      'course_id': courseId,
      'task_id': taskId,
      'metadata': metadata ?? {},
    });
    return resp.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getUserState(String uid) async {
    final resp = await _dio.get('/api/orchestrator/state/$uid');
    return resp.data as Map<String, dynamic>;
  }

  // ── Engagement ───────────────────────────────────────
  Future<Map<String, dynamic>> getCharacterTip(String uid,
      {String topic = "today's study material"}) async {
    final resp = await _dio.post('/api/engagement/tip',
        queryParameters: {'uid': uid, 'topic': topic});
    return resp.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> switchCharacter(
      String uid, String characterId) async {
    final resp = await _dio.put('/api/engagement/character', data: {
      'uid': uid,
      'character': characterId,
    });
    return resp.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getCharacters() async {
    final resp = await _dio.get('/api/engagement/characters');
    return resp.data as Map<String, dynamic>;
  }

  // ── Content ──────────────────────────────────────────
  Future<Map<String, dynamic>> getDailyQuest(
      String uid, String courseId) async {
    final resp = await _dio.post('/api/content/daily-quest', data: {
      'uid': uid,
      'course_id': courseId,
    });
    return resp.data as Map<String, dynamic>;
  }

  // ── Analytics ────────────────────────────────────────
  Future<Map<String, dynamic>> getWeeklyInsights(String uid,
      {String? courseId}) async {
    final params = <String, dynamic>{};
    if (courseId != null) params['course_id'] = courseId;
    final resp = await _dio.get('/api/analytics/$uid/weekly',
        queryParameters: params);
    return resp.data as Map<String, dynamic>;
  }

  // ── XP & Achievements ───────────────────────────────
  Future<Map<String, dynamic>> getXP(String uid) async {
    final resp = await _dio.get('/api/analytics/xp/$uid');
    return resp.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getAchievements(String uid) async {
    final resp = await _dio.get('/api/analytics/achievements/$uid');
    return resp.data as Map<String, dynamic>;
  }

  // ── Leaderboard ──────────────────────────────────────
  Future<Map<String, dynamic>> getLeaderboard(String league) async {
    final resp = await _dio.get('/api/analytics/leaderboard/$league');
    return resp.data as Map<String, dynamic>;
  }
  // ── Streak ───────────────────────────────────────────────
  Future<Map<String, dynamic>> getStreak(String uid) async {
    final resp = await _dio.get('/api/analytics/streak/$uid');
    return resp.data as Map<String, dynamic>;
  }

  // ── Profile / Settings ──────────────────────────────────
  Future<Map<String, dynamic>> getProfile(String uid) async {
    final resp = await _dio.get('/api/analytics/profile/$uid');
    return resp.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateProfile(
      String uid, Map<String, dynamic> updates) async {
    final resp =
        await _dio.put('/api/analytics/profile/$uid', data: updates);
    return resp.data as Map<String, dynamic>;
  }

  // ── Skill Path ──────────────────────────────────────────
  Future<Map<String, dynamic>> getSkillPath(String uid,
      {String? courseId}) async {
    final params = <String, dynamic>{};
    if (courseId != null) params['course_id'] = courseId;
    final resp = await _dio.get('/api/analytics/skill-path/$uid',
        queryParameters: params);
    return resp.data as Map<String, dynamic>;
  }

  // ── FCM Token Registration ──────────────────────────────
  Future<void> registerFcmToken({
    required String uid,
    required String token,
  }) async {
    await _dio.post('/api/engagement/register-token', queryParameters: {
      'uid': uid,
      'token': token,
    });
  }
}

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:paceshift/services/api_service.dart';

/// Handles FCM initialization, token registration, and incoming messages.
class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final ApiService _api;
  String? _uid;

  NotificationService(this._api);

  /// Call once after login. Requests permission, gets token, registers with backend.
  Future<void> initialize(String uid) async {
    _uid = uid;

    // Request permission (iOS + web prompt, Android auto-granted)
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('User declined push notifications');
      return;
    }

    // Get FCM token and register with backend
    final token = await _messaging.getToken();
    if (token != null) {
      await _registerToken(token);
    }

    // Listen for token refreshes
    _messaging.onTokenRefresh.listen(_registerToken);

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Handle notification taps (app in background/terminated)
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    // Check if app was opened from a terminated-state notification
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(initialMessage);
    }
  }

  Future<void> _registerToken(String token) async {
    if (_uid == null) return;
    try {
      await _api.registerFcmToken(uid: _uid!, token: token);
      debugPrint('FCM token registered');
    } catch (e) {
      debugPrint('Failed to register FCM token: $e');
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('Foreground notification: ${message.notification?.title}');
    // The message is received while app is open — could show an in-app banner.
    // The notification data contains character, type, notification_id.
    final data = message.data;
    debugPrint('Data: $data');
  }

  void _handleNotificationTap(RemoteMessage message) {
    debugPrint('Notification tapped: ${message.data}');
    // Deep-link based on notification type.
    // e.g. type=streak_at_risk → navigate to dashboard
    // This can be wired to GoRouter via a global navigator key.
  }
}

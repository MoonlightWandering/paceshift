import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:paceshift/providers/user_session_provider.dart';
import 'package:paceshift/services/api_service.dart';
import 'package:paceshift/services/notification_service.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _nameController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _proceed() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = ApiService();
      final email = _emailController.text.trim();
      // Generate a uid from email or name for MVP
      final uid = email.isNotEmpty
          ? email.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')
          : name.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');

      await api.register(uid: uid, name: name, email: email);
      await ref.read(userSessionProvider.notifier).login(uid, name, email: email);

      // Initialize FCM push notifications
      await NotificationService(api).initialize(uid);

      if (mounted) context.go('/onboarding/upload');
    } catch (e) {
      // If register fails (user exists), try login
      try {
        final email = _emailController.text.trim();
        final name = _nameController.text.trim();
        final uid = email.isNotEmpty
            ? email.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')
            : name.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');

        final api = ApiService();
        final data = await api.login(uid);
        await ref.read(userSessionProvider.notifier).login(uid, name, email: email);

        // Initialize FCM push notifications
        await NotificationService(api).initialize(uid);

        // If they already have a course, go to dashboard
        final courseId = data['course_id'] as String?;
        if (courseId != null && courseId.isNotEmpty) {
          await ref.read(userSessionProvider.notifier).setCourseId(courseId);
          if (mounted) context.go('/dashboard');
        } else {
          if (mounted) context.go('/onboarding/upload');
        }
      } catch (e2) {
        setState(() => _error = 'Could not connect to server. Is the backend running?');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 2),
              Text(
                'PaceShift',
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Your AI learning companion',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.white60,
                    ),
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Your name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: const Color(0xFF1E1E2A),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: 'Email (optional)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: const Color(0xFF1E1E2A),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 24),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ),
              FilledButton(
                onPressed: _isLoading ? null : _proceed,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Get Started', style: TextStyle(fontSize: 16)),
              ),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}

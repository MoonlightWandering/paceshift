import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:paceshift/providers/user_session_provider.dart';
import 'package:paceshift/services/api_service.dart';

class SetGoalsScreen extends ConsumerStatefulWidget {
  const SetGoalsScreen({super.key});

  @override
  ConsumerState<SetGoalsScreen> createState() => _SetGoalsScreenState();
}

class _SetGoalsScreenState extends ConsumerState<SetGoalsScreen> {
  double _weeklyHours = 10.0;
  DateTime? _goalDate;
  bool _isLoading = false;
  String? _error;

  Future<void> _pickGoalDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now().add(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _goalDate = picked);
    }
  }

  Future<void> _generate() async {
    final session = ref.read(userSessionProvider);
    if (session == null || session.courseId == null) {
      context.go('/login');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = ApiService();
      await api.generateSchedule(
        uid: session.uid,
        courseId: session.courseId!,
        weeklyHours: _weeklyHours,
        goalDate: _goalDate?.toIso8601String().split('T').first,
      );

      // Save weekly hours preference
      await api.updateProfile(session.uid, {'weekly_hours': _weeklyHours});

      if (mounted) context.go('/onboarding/character');
    } catch (e) {
      setState(() => _error = 'Failed to generate schedule: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set Your Goals')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'How much time can you commit per week?',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: _weeklyHours,
                      min: 1,
                      max: 40,
                      divisions: 39,
                      label: '${_weeklyHours.round()}h/week',
                      onChanged: (v) => setState(() => _weeklyHours = v),
                    ),
                  ),
                  SizedBox(
                    width: 64,
                    child: Text(
                      '${_weeklyHours.round()}h',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 18),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Text(
                'When do you want to finish? (optional)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickGoalDate,
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  _goalDate != null
                      ? '${_goalDate!.day}/${_goalDate!.month}/${_goalDate!.year}'
                      : 'Pick a target date',
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const Spacer(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 13),
                      textAlign: TextAlign.center),
                ),
              FilledButton(
                onPressed: _isLoading ? null : _generate,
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
                    : const Text('Generate My Schedule',
                        style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

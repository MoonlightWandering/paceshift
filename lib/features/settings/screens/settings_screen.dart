import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:paceshift/models/character_model.dart';
import 'package:paceshift/features/onboarding/widgets/character_card.dart';
import 'package:paceshift/providers/user_session_provider.dart';
import 'package:paceshift/providers/engagement_provider.dart';
import 'package:paceshift/services/api_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  CharacterId _selectedCharacter = CharacterId.coachKaze;
  double _weeklyHours = 10.0;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 9, minute: 0);
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = ref.read(userSessionProvider);
    if (session == null) return;

    try {
      final api = ApiService();
      final data = await api.getProfile(session.uid);
      final prefs = data['preferences'] as Map<String, dynamic>? ?? {};
      final charStr = prefs['character'] as String?;
      if (charStr != null) {
        _selectedCharacter = characterIdFromString(charStr);
      }
      final hours = prefs['weekly_hours'];
      if (hours != null) {
        _weeklyHours = (hours as num).toDouble();
      }
      final reminder = prefs['daily_reminder_time'] as String?;
      if (reminder != null && reminder.contains(':')) {
        final parts = reminder.split(':');
        _reminderTime = TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 9,
            minute: int.tryParse(parts[1]) ?? 0);
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _save() async {
    final session = ref.read(userSessionProvider);
    if (session == null) return;

    setState(() => _isSaving = true);
    try {
      final api = ApiService();
      await api.switchCharacter(
          session.uid, characterIdToString(_selectedCharacter));
      await api.updateProfile(session.uid, {
        'weekly_hours': _weeklyHours,
        'daily_reminder_time':
            '${_reminderTime.hour.toString().padLeft(2, '0')}:${_reminderTime.minute.toString().padLeft(2, '0')}',
        'character': characterIdToString(_selectedCharacter),
      });
      ref.read(selectedCharacterProvider.notifier).state = _selectedCharacter;
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: const BackButton(),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Character selection
          Text(
            'Your Study Guide',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...allCharacters.map((c) => CharacterCard(
                character: c,
                isSelected: c.id == _selectedCharacter,
                onTap: () => setState(() => _selectedCharacter = c.id),
              )),

          const SizedBox(height: 24),

          // Weekly hours
          Text(
            'Weekly Study Hours',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Slider(
                  value: _weeklyHours,
                  min: 1,
                  max: 40,
                  divisions: 39,
                  label: '${_weeklyHours.round()}h',
                  onChanged: (v) => setState(() => _weeklyHours = v),
                ),
              ),
              SizedBox(
                width: 48,
                child: Text(
                  '${_weeklyHours.round()}h',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Reminder time
          Text(
            'Daily Reminder',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            tileColor: const Color(0xFF1E1E2A),
            leading: const Icon(Icons.alarm),
            title: Text(_reminderTime.format(context)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: _reminderTime,
              );
              if (picked != null) {
                setState(() => _reminderTime = picked);
              }
            },
          ),

          const SizedBox(height: 32),

          // Save button
          FilledButton(
            onPressed: _isSaving ? null : _save,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save Changes', style: TextStyle(fontSize: 16)),
          ),

          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 8),

          // Logout button
          OutlinedButton.icon(
            onPressed: () async {
              await ref.read(userSessionProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            label: const Text('Log Out',
                style: TextStyle(color: Colors.redAccent)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: const BorderSide(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }
}

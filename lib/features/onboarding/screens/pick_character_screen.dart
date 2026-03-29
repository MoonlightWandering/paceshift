import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:paceshift/models/character_model.dart';
import 'package:paceshift/features/onboarding/widgets/character_card.dart';
import 'package:paceshift/providers/user_session_provider.dart';
import 'package:paceshift/providers/engagement_provider.dart';
import 'package:paceshift/services/api_service.dart';

class PickCharacterScreen extends ConsumerStatefulWidget {
  const PickCharacterScreen({super.key});

  @override
  ConsumerState<PickCharacterScreen> createState() =>
      _PickCharacterScreenState();
}

class _PickCharacterScreenState extends ConsumerState<PickCharacterScreen> {
  CharacterId _selected = CharacterId.coachKaze;
  bool _isLoading = false;

  Future<void> _confirm() async {
    final session = ref.read(userSessionProvider);
    if (session == null) {
      context.go('/login');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final api = ApiService();
      await api.switchCharacter(session.uid, characterIdToString(_selected));
      ref.read(selectedCharacterProvider.notifier).state = _selected;
      if (mounted) context.go('/dashboard');
    } catch (_) {
      // Even if API fails, proceed with local selection
      ref.read(selectedCharacterProvider.notifier).state = _selected;
      if (mounted) context.go('/dashboard');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pick Your Guide')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Choose your AI study companion',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: allCharacters.length,
                itemBuilder: (context, index) {
                  final character = allCharacters[index];
                  return CharacterCard(
                    character: character,
                    isSelected: character.id == _selected,
                    onTap: () => setState(() => _selected = character.id),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: FilledButton(
                onPressed: _isLoading ? null : _confirm,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child:
                    const Text('Continue', style: TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

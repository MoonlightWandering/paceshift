import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:paceshift/models/character_model.dart';
import 'package:paceshift/providers/schedule_provider.dart';

final selectedCharacterProvider =
    StateProvider<CharacterId>((ref) => CharacterId.coachKaze);

final characterTipProvider = FutureProvider.family<String, String>(
  (ref, uid) async {
    final api = ref.read(apiServiceProvider);
    try {
      final data = await api.getCharacterTip(uid);
      return data['tip'] as String? ?? '';
    } catch (_) {
      return '';
    }
  },
);

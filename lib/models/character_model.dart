enum CharacterId { coachKaze, chillChad, professorStern, luna }

String characterIdToString(CharacterId c) {
  switch (c) {
    case CharacterId.coachKaze:
      return 'coach_kaze';
    case CharacterId.chillChad:
      return 'chill_chad';
    case CharacterId.professorStern:
      return 'professor_stern';
    case CharacterId.luna:
      return 'luna';
  }
}

CharacterId characterIdFromString(String s) {
  switch (s) {
    case 'chill_chad':
      return CharacterId.chillChad;
    case 'professor_stern':
      return CharacterId.professorStern;
    case 'luna':
      return CharacterId.luna;
    default:
      return CharacterId.coachKaze;
  }
}

class GameCharacter {
  final CharacterId id;
  final String name;
  final String personalityPrompt;
  final String avatarAsset;
  final String notificationTone;

  const GameCharacter({
    required this.id,
    required this.name,
    required this.personalityPrompt,
    required this.avatarAsset,
    required this.notificationTone,
  });
}

const List<GameCharacter> allCharacters = [
  GameCharacter(
    id: CharacterId.coachKaze,
    name: 'Coach Kaze',
    personalityPrompt: '',
    avatarAsset: 'assets/characters/coach_kaze.json',
    notificationTone: 'dramatic',
  ),
  GameCharacter(
    id: CharacterId.chillChad,
    name: 'Chill Chad',
    personalityPrompt: '',
    avatarAsset: 'assets/characters/chill_chad.json',
    notificationTone: 'casual',
  ),
  GameCharacter(
    id: CharacterId.professorStern,
    name: 'Professor Stern',
    personalityPrompt: '',
    avatarAsset: 'assets/characters/professor_stern.json',
    notificationTone: 'formal',
  ),
  GameCharacter(
    id: CharacterId.luna,
    name: 'Luna',
    personalityPrompt: '',
    avatarAsset: 'assets/characters/luna.json',
    notificationTone: 'warm',
  ),
];

class Achievement {
  final String id;
  final String name;
  final String icon;
  final DateTime? earnedAt;

  const Achievement({
    required this.id,
    required this.name,
    this.icon = '🏆',
    this.earnedAt,
  });

  factory Achievement.fromJson(Map<String, dynamic> json) {
    return Achievement(
      id: json['id'] as String,
      name: json['name'] as String,
      icon: json['icon'] as String? ?? '🏆',
      earnedAt: json['earned_at'] != null
          ? DateTime.tryParse(json['earned_at'] as String)
          : null,
    );
  }
}

const List<Achievement> allAchievements = [
  Achievement(id: 'first_step', name: 'First Step', icon: '👣'),
  Achievement(id: 'week_warrior', name: 'Week Warrior', icon: '⚔️'),
  Achievement(id: 'comeback_kid', name: 'Comeback Kid', icon: '🔄'),
  Achievement(id: 'night_owl', name: 'Night Owl', icon: '🦉'),
  Achievement(id: 'early_bird', name: 'Early Bird', icon: '🐦'),
  Achievement(id: 'micro_master', name: 'Micro Master', icon: '🔬'),
  Achievement(id: 'syllabus_slayer', name: 'Syllabus Slayer', icon: '⚡'),
];

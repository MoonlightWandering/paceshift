class XPCalculator {
  static const int taskComplete = 10;
  static const int dailyQuest = 15;
  static const int moduleFinish = 50;
  static const int weekStreakBonus = 100;
  static const int comebackBonus = 25;

  static int levelFromXP(int xp) => (xp / 100).floor() + 1;

  static double progressToNextLevel(int xp) => (xp % 100) / 100.0;

  static int xpToNextLevel(int xp) => 100 - (xp % 100);
}

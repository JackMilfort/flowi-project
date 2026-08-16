import 'package:flutter/foundation.dart';

class UserProgress extends ChangeNotifier {
  int level = 1;
  double currentXP = 0;
  int totalSavings = 0;
  int streakDays = 0;
  DateTime? lastSaveDate;
  String avatarSkin = 'default';

  double get xpRequired => (100 * level * level).toDouble();
  double get progressPercent => currentXP / xpRequired;

  void addXP(double amount) {
    currentXP += amount;
    while (currentXP >= xpRequired) {
      currentXP -= xpRequired;
      level++;
      notifyListeners();
    }
    notifyListeners();
  }

  void recordSavings(int amount) {
    totalSavings += amount;
    final today = DateTime.now();
    if (lastSaveDate != null) {
      final diff = today.difference(lastSaveDate!).inDays;
      if (diff == 1) {
        streakDays++;
      } else if (diff > 1) {
        streakDays = 1;
      }
    } else {
      streakDays = 1;
    }
    lastSaveDate = today;
    notifyListeners();
  }
}

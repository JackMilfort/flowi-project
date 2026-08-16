import '../../core/models.dart';

class SavingsService {
  final UserProgress progress;

  SavingsService(this.progress);

  double calculateXP(int amount) {
    const baseXP = 10.0;
    var xp = amount * baseXP;
    
    if (progress.streakDays >= 3) {
      xp *= 1.5;
    }
    
    return xp;
  }

  void addSavings(int amount, String description) {
    progress.recordSavings(amount);
    
    final xp = calculateXP(amount);
    progress.addXP(xp);
    
    print('💰 Ahorro: \$${amount} | XP ganada: ${xp.toInt()} | Racha: ${progress.streakDays} días');
  }
}

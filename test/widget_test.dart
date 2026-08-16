import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/models.dart';

void main() {
  test('UserProgress inicia con valores por defecto', () {
    final p = UserProgress();
    expect(p.level, 1);
    expect(p.cash, 0);
    expect(p.energy, 10);
  });
}

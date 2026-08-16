# Flowi — Segunda Vida: Plan de Implementación

> **Para agentes:** Sigue este plan tarea por tarea. Usa `superpowers:executing-plans` o ejecución subagente. Pasos con checkbox (`- [ ]`) para seguimiento.

**Goal:** Transformar Flowi en una simulación de vida (trabajo, educación, CV, emprendimiento, crédito) sobre el mundo isométrico existente, con persistencia en Firestore.

**Architecture:** Un único estado `UserProgress` (ChangeNotifier + provider) que concentra toda la vida del personaje; servicios puros por dominio (`job`, `education`, `business`, `loan`, `time`, `achievement`) que mutan el estado; auto-guardado con debounce a Firestore; UI en `GameScreenRPG` con HUD y paneles inferiores por sistema.

**Tech Stack:** Flutter 3.44, provider, firebase_core, firebase_auth, cloud_firestore, google_fonts, intl.

## Global Constraints

- SDK Dart `^3.12.2`; Flutter `3.44.9`.
- Estado único: `UserProgress` en `lib/core/models.dart` (ChangeNotifier).
- Servicios de dominio NO importan Firebase (testeables con flutter_test). Solo `AuthService` y `main.dart` tocan Firebase.
- Catálogo curado en `lib/core/catalog.dart` (sin APIs externas por ahora).
- Idioma de UI: español. Moneda: `$` (sin céntimos, enteros).
- Fórmula XP: `monto × 10` (×1.5 si `loginStreak >= 3`).
- No se usa `print` en producción; eliminar `withOpacity` → `.withValues`.
- El comando de flutter es `/usr/local/bin/flutter` (no está en PATH).
- El proyecto NO es repo git: la Tarea 1 inicializa git.
- Los tests corren con `flutter test`; verificación estática con `flutter analyze`.

---

## FASE 1 — FUNDACIÓN

### Task 1: Repo git, arreglar errores de compilación y limpiar código muerto

**Files:**
- Create: `.gitignore` (raíz)
- Modify: `lib/features/game/rpg_world_3d.dart:232-259` (controles táctiles)
- Delete: `lib/features/game/game_screen_premium.dart`, `lib/features/game/cyber_avatar.dart`
- Modify: `lib/features/auth/welcome_screen.dart:69-73` (navegación a GameScreenRPG)
- Modify: `lib/main.dart:8` (quitar import premium), `lib/features/game/game_screen_rpg.dart:13` (quitar var sin usar)
- Rewrite: `test/widget_test.dart`

**Interfaces:**
- Consumes: nada.
- Produces: repo git limpio; la app compila; `GameScreenRPG` como único screen de juego.

- [ ] **Step 1: Inicializar git y crear .gitignore**

```bash
cd /Users/jackmilfort/Desktop/flowi-project
git init
```

Create `.gitignore`:

```gitignore
.dart_tool/
build/
.DS_Store
*.iml
.idea/
.kilo/
.qodo/
```

- [ ] **Step 2: Arreglar el error de compilación en controles táctiles**

En `lib/features/game/rpg_world_3d.dart`, reemplazar el `GestureDetector` del método `_buildTouchControl`. El error: `onPointerUp` no existe en GestureDetector.

```dart
Widget _buildTouchControl(IconData icon, LogicalKeyboardKey key) {
  return GestureDetector(
    onTapDown: (_) {
      _pressedKeys.add(key);
      if (!_animationController.isAnimating) {
        _animationController.repeat();
      }
      setState(() => isMoving = true);
      _updatePosition();
    },
    onTapUp: (_) {
      _pressedKeys.remove(key);
      if (_pressedKeys.isEmpty) {
        _animationController.stop();
        setState(() => isMoving = false);
      }
    },
    child: Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: Colors.white, size: 30),
    ),
  );
}
```

- [ ] **Step 3: Eliminar código muerto y corregir navegación**

Borrar `lib/features/game/game_screen_premium.dart` y `lib/features/game/cyber_avatar.dart`.

En `lib/main.dart:8` eliminar la línea `import 'features/game/game_screen_premium.dart';`.

En `lib/features/game/game_screen_rpg.dart:13` eliminar la línea `final savingsService = context.watch<SavingsService>();` y el import `'../../features/savings/savings_service.dart'`.

En `lib/features/auth/welcome_screen.dart:69-73`, el botón tras login exitoso debe ir a `GameScreenRPG` (no a Premium) y depender del `AuthWrapper` (no `pushReplacement`):

```dart
onPressed: () async {
  final success = await authService.signInAnonymously();
  if (success && context.mounted) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => const GameScreenRPG(),
      ),
    );
  }
},
```

y cambiar el import de la línea 5:

```dart
import '../game/game_screen_rpg.dart';
```

- [ ] **Step 4: Reescribir el test obsoleto**

Reescribir `test/widget_test.dart` con un smoke test válido del HUD de `GameScreenRPG` (mínimo; el HUD se hará en Task 9, por ahora solo verifica que compila el árbol mínimo):

```dart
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
```

- [ ] **Step 5: Verificar**

```bash
/usr/local/bin/flutter analyze
/usr/local/bin/flutter test
```

Expected: `flutter analyze` sin errores (pueden quedar avisos de `withOpacity`); `flutter test` PASS (1 test).

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "chore: init repo, fix compile errors, remove dead screens"
```

---

### Task 2: Modelo de datos extendido (models.dart)

**Files:**
- Modify: `lib/core/models.dart`
- Test: `test/core/models_test.dart`

**Interfaces:**
- Consumes: nada.
- Produces (usados por TODO el plan):
  - `class JobOffer { final String id; final String title; final String company; final int salary; final List<String> requiredSkills; final int minLevel; }` — ctor const.
  - `class Course { final String id; final String title; final int price; final int durationDays; final String skill; int remainingDays; Course({...}); Map<String,dynamic> toMap(); static Course fromMap(Map) ; }`
  - `class Loan { final String id; final int amount; final double interestRate; final int termDays; final int dailyPayment; int remainingDays; Loan({...}); double get totalToPay; Map<String,dynamic> toMap(); static Loan fromMap(Map); }`
  - `class Business { final String id; final String name; final int investment; final int dailyIncome; final List<String> requiredSkills; const Business({...}); Map<String,dynamic> toMap(); static Business fromMap(Map); }`
  - `UserProgress extends ChangeNotifier` con campos nuevos (ver código) y métodos:
    - `double get xpRequired`, `double get progressPercent` (ya existen)
    - `void addXP(double amount)`
    - `void recordIncome(int amount)` — cash/totalSavings
    - `void spend(int amount)`
    - `void resetEnergy()`
    - `Map<String,dynamic> toMap()` / `void applyMap(Map<String,dynamic>)`

- [ ] **Step 1: Escribir el test que falla**

Create `test/core/models_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/models.dart';

void main() {
  group('UserProgress', () {
    test('inicia con valores por defecto', () {
      final p = UserProgress();
      expect(p.level, 1);
      expect(p.cash, 0);
      expect(p.totalSavings, 0);
      expect(p.energy, p.energyMax);
      expect(p.loginStreak, 0);
      expect(p.skills, isEmpty);
      expect(p.businesses, isEmpty);
    });

    test('recordIncome suma a cash y totalSavings', () {
      final p = UserProgress();
      p.recordIncome(500);
      expect(p.cash, 500);
      expect(p.totalSavings, 500);
    });

    test('spend no baja de cero', () {
      final p = UserProgress();
      p.recordIncome(100);
      p.spend(150);
      expect(p.cash, 0);
    });

    test('addXP sube de nivel', () {
      final p = UserProgress();
      p.addXP(p.xpRequired);
      expect(p.level, 2);
    });

    test('toMap/applyMap redondea el ciclo', () {
      final p = UserProgress()
        ..displayName = 'Ana'
        ..age = 25
        ..recordIncome(1000)
        ..skills.add('programacion')
        ..businesses.add(Business(
            id: 'cafeteria', name: 'Cafetería', investment: 8000,
            dailyIncome: 150, requiredSkills: ['gestion']));
      p.addXP(50);

      final p2 = UserProgress()..applyMap(p.toMap());
      expect(p2.displayName, 'Ana');
      expect(p2.age, 25);
      expect(p2.cash, 1000);
      expect(p2.skills, ['programacion']);
      expect(p2.businesses.single.name, 'Cafetería');
      expect(p2.level, 1);
      expect(p2.currentXP, closeTo(50, 0.01));
    });

    test('Course fromMap restaura remainingDays', () {
      final c = Course.fromMap(Course(
        id: 'excel', title: 'Excel', price: 150,
        durationDays: 2, skill: 'informatica_basica', remainingDays: 1).toMap());
      expect(c.remainingDays, 1);
    });
  });
}
```

- [ ] **Step 2: Correr el test y verificar que falla**

```bash
/usr/local/bin/flutter test test/core/models_test.dart
```

Expected: FAIL (no compila, `displayName` etc. no existen).

- [ ] **Step 3: Implementar el modelo**

Reemplazar `lib/core/models.dart` por completo:

```dart
import 'package:flutter/foundation.dart';

class JobOffer {
  final String id;
  final String title;
  final String company;
  final int salary;
  final List<String> requiredSkills;
  final int minLevel;

  const JobOffer({
    required this.id,
    required this.title,
    required this.company,
    required this.salary,
    this.requiredSkills = const [],
    this.minLevel = 1,
  });
}

class Course {
  final String id;
  final String title;
  final int price;
  final int durationDays;
  final String skill;
  int remainingDays;

  Course({
    required this.id,
    required this.title,
    required this.price,
    required this.durationDays,
    required this.skill,
    int? remainingDays,
  }) : remainingDays = remainingDays ?? durationDays;

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'price': price,
        'durationDays': durationDays,
        'skill': skill,
        'remainingDays': remainingDays,
      };

  static Course fromMap(Map<String, dynamic> map) => Course(
        id: map['id'] as String,
        title: map['title'] as String,
        price: map['price'] as int,
        durationDays: map['durationDays'] as int,
        skill: map['skill'] as String,
        remainingDays: map['remainingDays'] as int,
      );
}

class Loan {
  final String id;
  final int amount;
  final double interestRate;
  final int termDays;
  final int dailyPayment;
  int remainingDays;

  Loan({
    required this.id,
    required this.amount,
    required this.interestRate,
    required this.termDays,
    required this.dailyPayment,
    int? remainingDays,
  }) : remainingDays = remainingDays ?? termDays;

  double get totalToPay => amount * (1 + interestRate);

  Map<String, dynamic> toMap() => {
        'id': id,
        'amount': amount,
        'interestRate': interestRate,
        'termDays': termDays,
        'dailyPayment': dailyPayment,
        'remainingDays': remainingDays,
      };

  static Loan fromMap(Map<String, dynamic> map) => Loan(
        id: map['id'] as String,
        amount: map['amount'] as int,
        interestRate: (map['interestRate'] as num).toDouble(),
        termDays: map['termDays'] as int,
        dailyPayment: map['dailyPayment'] as int,
        remainingDays: map['remainingDays'] as int,
      );
}

class Business {
  final String id;
  final String name;
  final int investment;
  final int dailyIncome;
  final List<String> requiredSkills;

  const Business({
    required this.id,
    required this.name,
    required this.investment,
    required this.dailyIncome,
    this.requiredSkills = const [],
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'investment': investment,
        'dailyIncome': dailyIncome,
        'requiredSkills': requiredSkills,
      };

  static Business fromMap(Map<String, dynamic> map) => Business(
        id: map['id'] as String,
        name: map['name'] as String,
        investment: map['investment'] as int,
        dailyIncome: map['dailyIncome'] as int,
        requiredSkills:
            (map['requiredSkills'] as List).cast<String>(),
      );
}

class UserProgress extends ChangeNotifier {
  String displayName = 'Jugador';
  int age = 18;
  String avatarSkin = 'default';
  int level = 1;
  double currentXP = 0;
  int cash = 0;
  int totalSavings = 0;
  int loginStreak = 0;
  int energy = 10;
  int get energyMax => 10;
  String? jobId;
  List<JobOffer> availableOffers = [];
  List<Course> coursesInProgress = [];
  List<String> skills = [];
  List<String> experience = [];
  List<Loan> loans = [];
  List<Business> businesses = [];
  List<Map<String, dynamic>> buildings = [];
  List<String> unlockedAchievements = [];
  DateTime? lastLoginDate;
  DateTime? lastSaveDate;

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

  void recordIncome(int amount) {
    if (amount <= 0) return;
    cash += amount;
    totalSavings += amount;
    notifyListeners();
  }

  void spend(int amount) {
    if (amount <= 0) return;
    cash -= amount;
    if (cash < 0) cash = 0;
    notifyListeners();
  }

  void resetEnergy() {
    energy = energyMax;
    notifyListeners();
  }

  Map<String, dynamic> toMap() => {
        'displayName': displayName,
        'age': age,
        'avatarSkin': avatarSkin,
        'level': level,
        'currentXP': currentXP,
        'cash': cash,
        'totalSavings': totalSavings,
        'loginStreak': loginStreak,
        'jobId': jobId,
        'coursesInProgress':
            coursesInProgress.map((c) => c.toMap()).toList(),
        'skills': skills,
        'experience': experience,
        'loans': loans.map((l) => l.toMap()).toList(),
        'businesses': businesses.map((b) => b.toMap()).toList(),
        'buildings': buildings,
        'unlockedAchievements': unlockedAchievements,
        'lastLoginDate': lastLoginDate?.toIso8601String(),
        'lastSaveDate': lastSaveDate?.toIso8601String(),
      };

  void applyMap(Map<String, dynamic> map) {
    displayName = map['displayName'] as String? ?? 'Jugador';
    age = map['age'] as int? ?? 18;
    avatarSkin = map['avatarSkin'] as String? ?? 'default';
    level = map['level'] as int? ?? 1;
    currentXP = (map['currentXP'] as num?)?.toDouble() ?? 0;
    cash = map['cash'] as int? ?? 0;
    totalSavings = map['totalSavings'] as int? ?? 0;
    loginStreak = map['loginStreak'] as int? ?? 0;
    jobId = map['jobId'] as String?;
    coursesInProgress = (map['coursesInProgress'] as List? ?? [])
        .map((e) => Course.fromMap(e as Map<String, dynamic>))
        .toList();
    skills = (map['skills'] as List? ?? []).cast<String>();
    experience = (map['experience'] as List? ?? []).cast<String>();
    loans = (map['loans'] as List? ?? [])
        .map((e) => Loan.fromMap(e as Map<String, dynamic>))
        .toList();
    businesses = (map['businesses'] as List? ?? [])
        .map((e) => Business.fromMap(e as Map<String, dynamic>))
        .toList();
    buildings = (map['buildings'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    unlockedAchievements =
        (map['unlockedAchievements'] as List? ?? []).cast<String>();
    lastLoginDate = map['lastLoginDate'] != null
        ? DateTime.parse(map['lastLoginDate'] as String)
        : null;
    lastSaveDate = map['lastSaveDate'] != null
        ? DateTime.parse(map['lastSaveDate'] as String)
        : null;
    notifyListeners();
  }
}
```

- [ ] **Step 4: Correr el test y verificar que pasa**

```bash
/usr/local/bin/flutter test test/core/models_test.dart
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/models.dart test/core/models_test.dart
git commit -m "feat: extended life-sim data model"
```

---

### Task 3: Catálogo curado de trabajos y cursos

**Files:**
- Create: `lib/core/catalog.dart`
- Test: `test/core/catalog_test.dart`

**Interfaces:**
- Consumes: `JobOffer`, `Course`, `Business` de Task 2.
- Produces:
  - `class JobCatalog { static const List<JobOffer> all = [...]; }`
  - `class CourseCatalog { static const List<Course> all = [...]; }` (const; `remainingDays` se inicializa en ctor con valor no-const — usar `durationDays`)
  - `class BusinessCatalog { static const List<Business> all = [...]; }`

- [ ] **Step 1: Escribir el test que falla**

Create `test/core/catalog_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/catalog.dart';

void main() {
  test('catálogo de trabajos no vacío con salarios positivos', () {
    expect(JobCatalog.all, isNotEmpty);
    for (final j in JobCatalog.all) {
      expect(j.salary, greaterThan(0));
      expect(j.title, isNotEmpty);
    }
  });

  test('catálogo de cursos no vacío', () {
    expect(CourseCatalog.all, isNotEmpty);
    for (final c in CourseCatalog.all) {
      expect(c.price, greaterThan(0));
      expect(c.durationDays, greaterThan(0));
    }
  });

  test('catálogo de negocios no vacío', () {
    expect(BusinessCatalog.all, isNotEmpty);
  });

  test('trabajos de nivel 1 accesibles sin skills', () {
    final entry = JobCatalog.all
        .where((j) => j.minLevel <= 1 && j.requiredSkills.isEmpty)
        .toList();
    expect(entry, isNotEmpty, reason: 'el jugador novato debe tener opciones');
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/core/catalog_test.dart
```

Expected: FAIL (catalog.dart no existe).

- [ ] **Step 3: Implementar el catálogo**

Create `lib/core/catalog.dart`:

```dart
import 'models.dart';

class JobCatalog {
  static const List<JobOffer> all = [
    JobOffer(id: 'barista', title: 'Barista', company: 'Café Central',
        salary: 25, requiredSkills: [], minLevel: 1),
    JobOffer(id: 'cajero', title: 'Cajero', company: 'Supermercado Norte',
        salary: 30, requiredSkills: [], minLevel: 1),
    JobOffer(id: 'repartidor', title: 'Repartidor', company: 'Quick Delivery',
        salary: 35, requiredSkills: [], minLevel: 1),
    JobOffer(id: 'mesero', title: 'Mesero', company: 'Restaurante Azul',
        salary: 30, requiredSkills: [], minLevel: 1),
    JobOffer(id: 'vendedor', title: 'Vendedor de tienda', company: 'Tienda Centro',
        salary: 40, requiredSkills: [], minLevel: 2),
    JobOffer(id: 'aux_admin', title: 'Auxiliar administrativo', company: 'Oficinas MC',
        salary: 45, requiredSkills: ['informatica_basica'], minLevel: 2),
    JobOffer(id: 'recepcionista', title: 'Recepcionista', company: 'Hotel Mirador',
        salary: 40, requiredSkills: ['comunicacion'], minLevel: 2),
    JobOffer(id: 'desarrollador_jr', title: 'Desarrollador Junior', company: 'TechNova',
        salary: 90, requiredSkills: ['programacion'], minLevel: 3),
    JobOffer(id: 'disenador', title: 'Diseñador Gráfico', company: 'Agencia Pixel',
        salary: 70, requiredSkills: ['diseno'], minLevel: 3),
    JobOffer(id: 'analista_datos', title: 'Analista de Datos', company: 'DataHub',
        salary: 110, requiredSkills: ['programacion', 'analisis_datos'], minLevel: 4),
    JobOffer(id: 'gerente', title: 'Gerente de Proyectos', company: 'Consultora X',
        salary: 140, requiredSkills: ['liderazgo', 'gestion'], minLevel: 5),
    JobOffer(id: 'desarrollador_senior', title: 'Desarrollador Senior', company: 'TechNova',
        salary: 160, requiredSkills: ['programacion', 'arquitectura'], minLevel: 5),
  ];
}

class CourseCatalog {
  static final List<Course> all = [
    Course(id: 'excel', title: 'Excel desde cero', price: 150,
        durationDays: 2, skill: 'informatica_basica'),
    Course(id: 'comunicacion', title: 'Comunicación efectiva', price: 200,
        durationDays: 2, skill: 'comunicacion'),
    Course(id: 'finanzas', title: 'Finanzas personales', price: 250,
        durationDays: 3, skill: 'finanzas'),
    Course(id: 'marketing', title: 'Marketing digital', price: 400,
        durationDays: 5, skill: 'marketing'),
    Course(id: 'diseno', title: 'Diseño gráfico intro', price: 350,
        durationDays: 4, skill: 'diseno'),
    Course(id: 'programacion', title: 'Programación básica', price: 500,
        durationDays: 7, skill: 'programacion'),
    Course(id: 'gestion', title: 'Gestión de proyectos', price: 600,
        durationDays: 7, skill: 'gestion'),
    Course(id: 'datos', title: 'Análisis de datos', price: 800,
        durationDays: 10, skill: 'analisis_datos'),
    Course(id: 'liderazgo', title: 'Liderazgo y gestión', price: 900,
        durationDays: 10, skill: 'liderazgo'),
    Course(id: 'arquitectura', title: 'Arquitectura de software', price: 1200,
        durationDays: 14, skill: 'arquitectura'),
  ];
}

class BusinessCatalog {
  static const List<Business> all = [
    Business(id: 'food_truck', name: 'Food Truck', investment: 3000,
        dailyIncome: 60, requiredSkills: []),
    Business(id: 'tienda_online', name: 'Tienda Online', investment: 5000,
        dailyIncome: 90, requiredSkills: ['marketing']),
    Business(id: 'cafeteria', name: 'Cafetería', investment: 8000,
        dailyIncome: 150, requiredSkills: ['gestion']),
    Business(id: 'consultoria', name: 'Consultoría', investment: 12000,
        dailyIncome: 220, requiredSkills: ['liderazgo', 'gestion']),
    Business(id: 'startup_tech', name: 'Startup Tech', investment: 20000,
        dailyIncome: 350, requiredSkills: ['programacion', 'marketing']),
  ];
}
```

Nota: `Course` no es const (tiene campo mutable `remainingDays`), por eso `CourseCatalog.all` es `static final` con `Course(...)` no-const. `JobCatalog`/`BusinessCatalog` son const.

- [ ] **Step 4: Correr y verificar que pasa**

```bash
/usr/local/bin/flutter test test/core/catalog_test.dart
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/catalog.dart test/core/catalog_test.dart
git commit -m "feat: curated job, course and business catalog"
```

---

### Task 4: SavingsService adaptado a economía simulada

**Files:**
- Modify: `lib/features/savings/savings_service.dart`
- Test: `test/features/savings_service_test.dart`

**Interfaces:**
- Consumes: `UserProgress` de Task 2.
- Produces:
  - `class SavingsService { SavingsService(this.progress); double calculateXP(int amount); void recordIncome(int amount, String description); }`

- [ ] **Step 1: Escribir el test que falla**

Create `test/features/savings_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/features/savings/savings_service.dart';

void main() {
  test('calculateXP base = monto * 10', () {
    final s = SavingsService(UserProgress());
    expect(s.calculateXP(100), 1000.0);
  });

  test('calculateXP multiplica por 1.5 con racha de login >= 3', () {
    final p = UserProgress()..loginStreak = 3;
    final s = SavingsService(p);
    expect(s.calculateXP(100), 1500.0);
  });

  test('recordIncome suma cash, totalSavings y XP', () {
    final p = UserProgress();
    final s = SavingsService(p);
    s.recordIncome(100, 'salario');
    expect(p.cash, 100);
    expect(p.totalSavings, 100);
    expect(p.currentXP, 1000.0);
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/features/savings_service_test.dart
```

Expected: FAIL (`calculateXP` espera `progress.streakDays` que ya no existe; `recordSavings` ya no existe).

- [ ] **Step 3: Implementar**

Reemplazar `lib/features/savings/savings_service.dart`:

```dart
import '../../core/models.dart';

class SavingsService {
  final UserProgress progress;

  SavingsService(this.progress);

  double calculateXP(int amount) {
    var xp = amount * 10.0;
    if (progress.loginStreak >= 3) {
      xp *= 1.5;
    }
    return xp;
  }

  void recordIncome(int amount, String description) {
    progress.recordIncome(amount);
    progress.addXP(calculateXP(amount));
  }
}
```

- [ ] **Step 4: Correr y verificar que pasa**

```bash
/usr/local/bin/flutter test test/features/savings_service_test.dart
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/savings/savings_service.dart test/features/savings_service_test.dart
git commit -m "feat: adapt savings service to simulated economy"
```

---

### Task 5: Persistencia con auto-guardado (Firestore)

**Files:**
- Modify: `lib/core/services/auth_service.dart`
- Modify: `lib/main.dart`
- Test: `test/core/auth_service_test.dart` (solo serialización vía `UserProgress.toMap`, sin Firebase)

**Interfaces:**
- Consumes: `UserProgress` de Task 2 (su `toMap`/`applyMap`).
- Produces:
  - `AuthService.saveProgress(UserProgress progress)` → guarda todo el estado en `users/<uid>`.
  - `AuthService.loadProgress(UserProgress progress)` → llena el modelo (devuelve bool éxito).
  - `AuthService.attachAutoSave(UserProgress progress)` → listener con debounce 1s.
  - En `main.dart`: `AuthWrapper` carga el progreso y arranca el auto-save tras login.

- [ ] **Step 1: Escribir el test que falla (serialización round-trip)**

Create `test/core/auth_service_test.dart` (no toca Firebase; testea el contrato de guardado):

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/models.dart';

void main() {
  test('toMap incluye todos los campos de vida', () {
    final p = UserProgress()
      ..displayName = 'Ana'
      ..age = 25
      ..jobId = 'barista'
      ..recordIncome(500)
      ..skills.add('programacion')
      ..businesses.add(Business(
          id: 'cafeteria', name: 'Cafetería', investment: 8000,
          dailyIncome: 150, requiredSkills: ['gestion']));
    final map = p.toMap();
    expect(map['displayName'], 'Ana');
    expect(map['jobId'], 'barista');
    expect(map['skills'], contains('programacion'));
    expect(map['businesses'], isNotEmpty);
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/core/auth_service_test.dart
```

Expected: PASS (el contrato ya existe por Task 2) — este test es de regresión; si pasa, continuar.

- [ ] **Step 3: Implementar auto-save en AuthService**

Modificar `lib/core/services/auth_service.dart`:

```dart
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? _user;
  bool _isLoading = false;
  Timer? _saveTimer;

  bool get isAuthenticated => _user != null;
  bool get isLoading => _isLoading;
  User? get user => _user;
  String? get userId => _user?.uid;

  AuthService() {
    _auth.authStateChanges().listen((user) {
      _user = user;
      notifyListeners();
    });
  }

  Future<bool> signInAnonymously() async {
    try {
      _isLoading = true;
      notifyListeners();
      final credential = await _auth.signInAnonymously();
      _user = credential.user;
      if (_user != null) {
        await _initializeUserDocument(_user!.uid);
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      debugPrint('Error en login anónimo: $e');
      return false;
    }
  }

  Future<void> _initializeUserDocument(String uid) async {
    final docRef = _firestore.collection('users').doc(uid);
    final doc = await docRef.get();
    if (!doc.exists) {
      await docRef.set({
        ...UserProgress().toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  /// Guarda el progreso completo del jugador.
  Future<void> saveProgress(UserProgress progress) async {
    if (_user == null) return;
    await _firestore.collection('users').doc(_user!.uid).set(
      {
        ...progress.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Carga el progreso en el modelo. Devuelve false si no hay datos.
  Future<bool> loadProgress(UserProgress progress) async {
    if (_user == null) return false;
    final doc = await _firestore.collection('users').doc(_user!.uid).get();
    if (!doc.exists) return false;
    progress.applyMap(doc.data()!);
    return true;
  }

  /// Suscribe auto-guardado con debounce de 1 segundo a los cambios del modelo.
  void attachAutoSave(UserProgress progress) {
    progress.addListener(() {
      _saveTimer?.cancel();
      _saveTimer = Timer(const Duration(seconds: 1), () {
        saveProgress(progress);
      });
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  Future<void> signOut() async {
    _saveTimer?.cancel();
    await _auth.signOut();
    _user = null;
    notifyListeners();
  }
}
```

- [ ] **Step 4: Conectar en main.dart**

Modificar `lib/main.dart` para que, tras el login, cargue progreso y active auto-save. `AuthWrapper` pasa de Stateless a Stateful para coordinar la carga:

```dart
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});
  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _loaded = false;

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();
    final progress = context.watch<UserProgress>();

    if (authService.isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
        ),
      );
    }

    if (!authService.isAuthenticated) {
      return const WelcomeScreen();
    }

    if (!_loaded) {
      Future.microtask(() async {
        await authService.loadProgress(progress);
        authService.attachAutoSave(progress);
        if (mounted) setState(() => _loaded = true);
      });
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
        ),
      );
    }

    return GameScreenRPG();
  }
}
```

Y en `FlowiApp`, envolver `UserProgress` con `ChangeNotifierProxyProvider` para que exista uno solo ligado al auth… no es necesario: el `ChangeNotifierProvider(create: (_) => UserProgress())` existente ya sirve. Quitar `welcome_screen.dart`'s `pushReplacement` si `AuthWrapper` gestiona el flujo (la Tarea 1 ya lo dejó redirigiendo a GameScreenRPG; ahora AuthWrapper decide). Simplificar: el botón de welcome ya no navega; solo llama `signInAnonymously()` y AuthWrapper se encarga:

```dart
onPressed: () async {
  await authService.signInAnonymously();
},
```

- [ ] **Step 5: Verificar**

```bash
/usr/local/bin/flutter analyze
/usr/local/bin/flutter test
```

Expected: sin errores; todos los tests PASS. (El flujo Firestore se verifica manualmente con `flutter run -d chrome` si hay credenciales web configuradas en `firebase_options.dart`.)

- [ ] **Step 6: Commit**

```bash
git add lib/core/services/auth_service.dart lib/main.dart test/core/auth_service_test.dart
git commit -m "feat: firestore autosave with debounce and load on login"
```

---

## FASE 2 — IDENTIDAD Y TRABAJO

### Task 6: Pantalla de creación de personaje

**Files:**
- Create: `lib/features/auth/create_character_screen.dart`
- Modify: `lib/main.dart` (AuthWrapper → si no hay `displayName` configurado, ir a CreateCharacter)
- Modify: `lib/features/auth/welcome_screen.dart` (si aplica)
- Test: `test/features/create_character_test.dart`

**Interfaces:**
- Consumes: `UserProgress`.
- Produces:
  - `class CreateCharacterScreen extends StatefulWidget` — setea `displayName` y `age`; al confirmar, `Navigator.pop` o callback `onCreated()`.

- [ ] **Step 1: Escribir el test que falla**

Create `test/features/create_character_test.dart` (widget test del formulario):

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/features/auth/create_character_screen.dart';

void main() {
  testWidgets('crear personaje guarda nombre y edad', (tester) async {
    final progress = UserProgress();
    await tester.pumpWidget(MaterialApp(
      home: CreateCharacterScreen(
        progress: progress,
        onCreated: () {},
      ),
    ));

    await tester.enterText(
        find.byType(TextField).first, 'Ana');
    await tester.enterText(
        find.byType(TextField).at(1), '25');
    await tester.tap(find.text('CREAR PERSONAJE'));
    await tester.pump();

    expect(progress.displayName, 'Ana');
    expect(progress.age, 25);
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/features/create_character_test.dart
```

Expected: FAIL (archivo no existe).

- [ ] **Step 3: Implementar la pantalla**

Create `lib/features/auth/create_character_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/models.dart';

class CreateCharacterScreen extends StatefulWidget {
  final UserProgress progress;
  final VoidCallback onCreated;

  const CreateCharacterScreen({
    super.key,
    required this.progress,
    required this.onCreated,
  });

  @override
  State<CreateCharacterScreen> createState() => _CreateCharacterScreenState();
}

class _CreateCharacterScreenState extends State<CreateCharacterScreen> {
  final _nameController = TextEditingController();
  final _ageController = TextEditingController(text: '18');

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  void _create() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe tu nombre')),
      );
      return;
    }
    final age = int.tryParse(_ageController.text) ?? 18;
    widget.progress.displayName = name;
    widget.progress.age = age;
    widget.progress.notifyListeners();
    widget.onCreated();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F0C29), Color(0xFF302B63), Color(0xFF24243E)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('🧑‍🚀', style: TextStyle(fontSize: 64)),
                  const SizedBox(height: 16),
                  Text('CREA TU SEGUNDA VIDA',
                      style: GoogleFonts.orbitron(
                          fontSize: 22, fontWeight: FontWeight.bold,
                          color: const Color(0xFF00F0FF))),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Tu nombre',
                      labelStyle: const TextStyle(color: Colors.white70),
                      enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.white24)),
                      focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(color: Color(0xFF00F0FF))),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _ageController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Tu edad',
                      labelStyle: const TextStyle(color: Colors.white70),
                      enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.white24)),
                      focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(color: Color(0xFF00F0FF))),
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _create,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00F0FF),
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15)),
                      ),
                      child: Text('CREAR PERSONAJE',
                          style: GoogleFonts.orbitron(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Conectar en AuthWrapper (main.dart)**

En `_AuthWrapperState.build`, tras cargar el progreso, decidir entre CreateCharacter y GameScreenRPG:

```dart
if (!_loaded) {
  Future.microtask(() async {
    await authService.loadProgress(progress);
    authService.attachAutoSave(progress);
    if (mounted) setState(() => _loaded = true);
  });
  return const Scaffold(
    body: Center(
      child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
    ),
  );
}

if (progress.displayName == 'Jugador' && progress.totalSavings == 0) {
  return CreateCharacterScreen(
    progress: progress,
    onCreated: () => setState(() {}),
  );
}

return GameScreenRPG();
```

- [ ] **Step 5: Correr tests**

```bash
/usr/local/bin/flutter test
```

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/features/auth/create_character_screen.dart lib/main.dart test/features/create_character_test.dart
git commit -m "feat: character creation screen"
```

---

### Task 7: JobService (ofertas, postulación, empleo, salario)

**Files:**
- Create: `lib/core/services/job_service.dart`
- Test: `test/core/services/job_service_test.dart`

**Interfaces:**
- Consumes: `UserProgress`, `JobCatalog` (Task 2/3).
- Produces:
  - `class JobService { JobService(this.progress); JobOffer get currentJob; List<JobOffer> generateOffers({int count, int Function(int max)? random}); double applyChance(JobOffer); bool apply(JobOffer, {double? forcedRoll}); void startJob(JobOffer); }`
  - `generateOffers` usa `random` si se pasa (para tests deterministas), si no `Random`.

- [ ] **Step 1: Escribir el test que falla**

Create `test/core/services/job_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/catalog.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/core/services/job_service.dart';

void main() {
  test('generateOffers filtra por nivel y respeta count', () {
    final p = UserProgress()..level = 1;
    final s = JobService(p);
    final offers = s.generateOffers(
        count: 3, random: (max) => 0);
    expect(offers.length, 3);
    expect(offers.every((o) => o.minLevel <= 1), isTrue);
  });

  test('applyChance sube con skills coincidentes', () {
    final p = UserProgress()..skills.add('programacion');
    final s = JobService(p);
    final jr = JobCatalog.all.firstWhere((j) => j.id == 'desarrollador_jr');
    final barista = JobCatalog.all.firstWhere((j) => j.id == 'barista');
    expect(s.applyChance(jr), greaterThan(s.applyChance(barista)));
  });

  test('apply exitoso asigna el empleo y consume energía', () {
    final p = UserProgress()..level = 5
      ..skills.addAll(['programacion', 'arquitectura']);
    final s = JobService(p);
    final offer = JobCatalog.all.firstWhere((j) => j.id == 'desarrollador_senior');
    final energyBefore = p.energy;
    final ok = s.apply(offer, forcedRoll: 0.0);
    expect(ok, isTrue);
    expect(p.jobId, offer.id);
    expect(p.energy, energyBefore - 1);
  });

  test('apply fallido no asigna empleo pero consume energía', () {
    final p = UserProgress();
    final s = JobService(p);
    final offer = JobCatalog.all.firstWhere((j) => j.id == 'desarrollador_senior');
    final energyBefore = p.energy;
    final ok = s.apply(offer, forcedRoll: 1.0);
    expect(ok, isFalse);
    expect(p.jobId, isNull);
    expect(p.energy, energyBefore - 1);
  });

  test('startJob registra experiencia previa', () {
    final p = UserProgress();
    final s = JobService(p);
    final barista = JobCatalog.all.firstWhere((j) => j.id == 'barista');
    final vendedor = JobCatalog.all.firstWhere((j) => j.id == 'vendedor');
    s.startJob(barista);
    s.startJob(vendedor);
    expect(p.experience, contains('Barista'));
    expect(p.jobId, 'vendedor');
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/core/services/job_service_test.dart
```

Expected: FAIL (job_service.dart no existe).

- [ ] **Step 3: Implementar**

Create `lib/core/services/job_service.dart`:

```dart
import 'dart:math';
import '../catalog.dart';
import '../models.dart';

class JobService {
  final UserProgress progress;

  JobService(this.progress);

  JobOffer get currentJob =>
      JobCatalog.all.firstWhere((j) => j.id == progress.jobId);

  List<JobOffer> generateOffers({
    int count = 3,
    int Function(int max)? random,
  }) {
    final pool = JobCatalog.all
        .where((j) => j.minLevel <= progress.level)
        .toList();
    final rnd = random ?? (max) => Random().nextInt(max);
    pool.shuffle(_Rng(rnd));
    final result = pool.take(count).toList();
    progress.availableOffers = result;
    progress.notifyListeners();
    return result;
  }

  double applyChance(JobOffer offer) {
    if (offer.minLevel > progress.level) return 0.05;
    var chance = 0.30;
    final missing = offer.requiredSkills
        .where((s) => !progress.skills.contains(s))
        .length;
    final has = offer.requiredSkills.length - missing;
    chance += has * 0.20;
    if (missing == 0 && offer.requiredSkills.isNotEmpty) chance = 0.90;
    return chance.clamp(0.05, 0.95);
  }

  bool apply(JobOffer offer, {double? forcedRoll}) {
    if (progress.energy < 1) return false;
    progress.energy--;
    final roll = forcedRoll ?? Random().nextDouble();
    if (roll <= applyChance(offer)) {
      startJob(offer);
      return true;
    }
    progress.notifyListeners();
    return false;
  }

  void startJob(JobOffer offer) {
    if (progress.jobId != null) {
      progress.experience.add(currentJob.title);
    }
    progress.jobId = offer.id;
    progress.notifyListeners();
  }
}

class _Rng implements Random {
  final int Function(int max) _next;
  _Rng(this._next);
  @override
  double nextDouble() => 0;
  @override
  int nextInt(int max) => _next(max);
  @override
  bool nextBool() => false;
}
```

- [ ] **Step 4: Correr y verificar que pasa**

```bash
/usr/local/bin/flutter test test/core/services/job_service_test.dart
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/job_service.dart test/core/services/job_service_test.dart
git commit -m "feat: job offers, application and employment"
```

---

### Task 8: TimeService (avance diario)

**Files:**
- Create: `lib/core/services/time_service.dart`
- Test: `test/core/services/time_service_test.dart`

**Interfaces:**
- Consumes: `UserProgress`, `JobService` (Task 7), `EducationService` (Task 10, se crea después — el TimeService debe tolerarlo; ver nota), `LoanService` (Task 13), `BusinessCatalog`.
  - **Nota de orden:** para no bloquear esta fase, `applyDailyTick` llama a `EducationService` y `LoanService`; el plan crea esos servicios en las Fases 3 y 4. Implementa `applyDailyTick` llamando a métodos que ya existan; si un servicio aún no existe, la llamada se añade cuando se cree el servicio (Task 10 y Task 13 añadirán una línea en `applyDailyTick`). Aquí se implementa con `EducationService` y `LoanService` ya declarados importando de `education_service.dart` y `loan_service.dart`; por tanto **crea primero stubs mínimos**:
    - `lib/core/services/education_service.dart` con `class EducationService { final UserProgress progress; EducationService(this.progress); void advanceCourses(int days) { progress.notifyListeners(); } }`
    - `lib/core/services/loan_service.dart` con `class LoanService { final UserProgress progress; LoanService(this.progress); void processPayments() { progress.notifyListeners(); } }`
  - (Las Tasks 10 y 13 reemplazarán esos stubs por implementaciones completas.)
- Produces:
  - `class TimeService { TimeService(this.progress); int daysSinceLastLogin(DateTime now); void applyDailyTick(DateTime now); void claimDailyBonus(); int nextBonus(); }`
  - `daysSinceLastLogin` devuelve 0 si nunca se conectó; máx. 30.
  - `applyDailyTick` (cada día): cobra salario, avanza cursos 1 día, procesa pagos de préstamos, cobra ingresos de negocios, regenera energía, sube loginStreak +1, genera 3 ofertas nuevas, setea lastLoginDate = now.
  - `claimDailyBonus` da `cash += nextBonus()`; `nextBonus` = `50 * min(loginStreak + 1, 7)`.

- [ ] **Step 1: Escribir el test que falla**

Create `test/core/services/time_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/catalog.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/core/services/time_service.dart';

void main() {
  final now = DateTime(2026, 8, 15);

  test('daysSinceLastLogin calcula días transcurridos', () {
    final p = UserProgress()..lastLoginDate = DateTime(2026, 8, 13);
    final t = TimeService(p);
    expect(t.daysSinceLastLogin(now), 2);
  });

  test('daysSinceLastLogin es 0 sin último login y cap 30', () {
    final p = UserProgress();
    final t = TimeService(p);
    expect(t.daysSinceLastLogin(now), 0);
    final p2 = UserProgress()..lastLoginDate = DateTime(2020, 1, 1);
    expect(TimeService(p2).daysSinceLastLogin(now), 30);
  });

  test('applyDailyTick cobra salario, regenera energía y sube racha', () {
    final p = UserProgress()
      ..jobId = 'barista'
      ..energy = 0;
    final t = TimeService(p);
    t.applyDailyTick(now);
    final salary = JobCatalog.all.firstWhere((j) => j.id == 'barista').salary;
    expect(p.cash, salary);
    expect(p.energy, p.energyMax);
    expect(p.loginStreak, 1);
    expect(p.lastLoginDate, now);
    expect(p.availableOffers.length, 3);
  });

  test('applyDailyTick procesa varios días de ausencia', () {
    final p = UserProgress()..jobId = 'barista';
    final t = TimeService(p);
    t.applyDailyTick(now);
    t.applyDailyTick(now.add(const Duration(days: 1)));
    t.applyDailyTick(now.add(const Duration(days: 2)));
    final salary = JobCatalog.all.firstWhere((j) => j.id == 'barista').salary;
    expect(p.cash, salary * 3);
    expect(p.loginStreak, 3);
  });

  test('claimDailyBonus otorga bonus creciente', () {
    final p = UserProgress();
    final t = TimeService(p);
    t.claimDailyBonus();
    expect(p.cash, 50);
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/core/services/time_service_test.dart
```

Expected: FAIL (no existe).

- [ ] **Step 3: Implementar stubs de EducationService y LoanService**

Create `lib/core/services/education_service.dart`:

```dart
import '../models.dart';

class EducationService {
  final UserProgress progress;
  EducationService(this.progress);

  void advanceCourses(int days) {
    progress.notifyListeners();
  }
}
```

Create `lib/core/services/loan_service.dart`:

```dart
import '../models.dart';

class LoanService {
  final UserProgress progress;
  LoanService(this.progress);

  void processPayments() {
    progress.notifyListeners();
  }
}
```

- [ ] **Step 4: Implementar TimeService**

Create `lib/core/services/time_service.dart`:

```dart
import '../catalog.dart';
import '../models.dart';
import 'education_service.dart';
import 'job_service.dart';
import 'loan_service.dart';

class TimeService {
  final UserProgress progress;

  TimeService(this.progress);

  int daysSinceLastLogin(DateTime now) {
    final last = progress.lastLoginDate;
    if (last == null) return 0;
    return now.difference(last).inDays.clamp(0, 30);
  }

  void applyDailyTick(DateTime now) {
    if (progress.jobId != null) {
      final job = JobCatalog.all.firstWhere((j) => j.id == progress.jobId);
      progress.recordIncome(job.salary);
    }
    EducationService(progress).advanceCourses(1);
    LoanService(progress).processPayments();
    for (final b in progress.businesses) {
      progress.recordIncome(b.dailyIncome);
    }
    progress.resetEnergy();
    progress.loginStreak++;
    JobService(progress).generateOffers(count: 3);
    progress.lastLoginDate = now;
    progress.notifyListeners();
  }

  int nextBonus() => 50 * (progress.loginStreak + 1).clamp(1, 7);

  void claimDailyBonus() {
    progress.recordIncome(nextBonus());
  }
}
```

- [ ] **Step 5: Correr y verificar que pasa**

```bash
/usr/local/bin/flutter test test/core/services/time_service_test.dart
```

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/core/services/time_service.dart lib/core/services/education_service.dart lib/core/services/loan_service.dart test/core/services/time_service_test.dart
git commit -m "feat: daily time tick with salary, energy and offers"
```

---

### Task 9: HUD y panel de trabajo (UI del juego)

**Files:**
- Modify: `lib/features/game/game_screen_rpg.dart`
- Create: `lib/features/game/widgets/hud_overlay.dart`
- Create: `lib/features/game/widgets/job_panel.dart`
- Test: `test/features/job_panel_test.dart`

**Interfaces:**
- Consumes: `UserProgress`, `SavingsService`, `JobService`, `TimeService`, `AchievementService` (Task 17).
- Produces:
  - `HudOverlay({required UserProgress progress, required VoidCallback onRegisterIncome, required VoidCallback onOpenJobs, required VoidCallback onOpenEducation, required VoidCallback onOpenBank, required VoidCallback onOpenBusiness, required VoidCallback onOpenCv})` — barra superior (nombre, nivel, XP bar, cash, energía, racha) + barra inferior de acciones.
  - `JobPanel({required UserProgress progress, required JobService jobService})` — bottom sheet con ofertas, chance, botón postular; muestra empleo actual.
  - `GameScreenRPG` pasa a ser el orquestador: HUD + botones que abren paneles.

- [ ] **Step 1: Escribir el test que falla**

Create `test/features/job_panel_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/core/services/job_service.dart';
import 'package:flowi/features/game/widgets/job_panel.dart';

void main() {
  testWidgets('JobPanel muestra ofertas disponibles', (tester) async {
    final p = UserProgress()..level = 1;
    final s = JobService(p);
    s.generateOffers(count: 3, random: (max) => 0);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: JobPanel(progress: p, jobService: s),
      ),
    ));
    expect(find.byIcon(Icons.send), findsWidgets);
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/features/job_panel_test.dart
```

Expected: FAIL (widgets no existen).

- [ ] **Step 3: Implementar HUD**

Create `lib/features/game/widgets/hud_overlay.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models.dart';

class HudOverlay extends StatelessWidget {
  final UserProgress progress;
  final VoidCallback onRegisterIncome;
  final VoidCallback onOpenJobs;
  final VoidCallback onOpenEducation;
  final VoidCallback onOpenBank;
  final VoidCallback onOpenBusiness;
  final VoidCallback onOpenCv;

  const HudOverlay({
    super.key,
    required this.progress,
    required this.onRegisterIncome,
    required this.onOpenJobs,
    required this.onOpenEducation,
    required this.onOpenBank,
    required this.onOpenBusiness,
    required this.onOpenCv,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${progress.displayName} · Nv ${progress.level}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16),
                          ),
                          Text(
                            '🔥 ${progress.loginStreak}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress.progressPercent.clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: Colors.white24,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF00F0FF)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('💰 \$${progress.cash}',
                              style: const TextStyle(color: Colors.white)),
                          Text('⚡ ${progress.energy}/${progress.energyMax}',
                              style: const TextStyle(color: Colors.white70)),
                          Text(
                            '${progress.currentXP.toInt()}/${progress.xpRequired.toInt()} XP',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _ActionButton(icon: Icons.payments, label: 'Ahorrar',
                      onTap: onRegisterIncome),
                  _ActionButton(icon: Icons.work, label: 'Empleo',
                      onTap: onOpenJobs),
                  _ActionButton(icon: Icons.school, label: 'Estudiar',
                      onTap: onOpenEducation),
                  _ActionButton(icon: Icons.account_balance, label: 'Banco',
                      onTap: onOpenBank),
                  _ActionButton(icon: Icons.storefront, label: 'Negocio',
                      onTap: onOpenBusiness),
                  _ActionButton(icon: Icons.badge, label: 'CV',
                      onTap: onOpenCv),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: const Color(0xFF00F0FF), size: 22),
            const SizedBox(height: 2),
            Text(label,
                style: GoogleFonts.rajdhani(
                    fontSize: 11, color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Implementar JobPanel**

Create `lib/features/game/widgets/job_panel.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/catalog.dart';
import '../../../core/models.dart';
import '../../../core/services/job_service.dart';

class JobPanel extends StatefulWidget {
  final UserProgress progress;
  final JobService jobService;
  const JobPanel({super.key, required this.progress, required this.jobService});

  @override
  State<JobPanel> createState() => _JobPanelState();
}

class _JobPanelState extends State<JobPanel> {
  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (context, scrollController) => Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Color(0xFF1a1a2e),
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('💼 EMPLEO', style: GoogleFonts.orbitron(
                fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 8),
            if (p.jobId != null)
              Text('Empleo actual: ${_currentJob(p).title} '
                  '(\$${_currentJob(p).salary}/día)',
                  style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                controller: scrollController,
                children: [
                  for (final offer in p.availableOffers)
                    _OfferTile(
                      offer: offer,
                      chance: widget.jobService.applyChance(offer),
                      energy: p.energy,
                      onApply: () => _apply(offer),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  JobOffer _currentJob(UserProgress p) =>
      JobCatalog.all.firstWhere((j) => j.id == p.jobId);

  void _apply(JobOffer offer) {
    final ok = widget.jobService.apply(offer);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? '🎉 ¡Conseguiste el empleo: ${offer.title}!'
          : '❌ No quedaste seleccionado para ${offer.title}'),
      behavior: SnackBarBehavior.floating,
    ));
    setState(() {});
  }
}

class _OfferTile extends StatelessWidget {
  final JobOffer offer;
  final double chance;
  final int energy;
  final VoidCallback onApply;

  const _OfferTile({required this.offer, required this.chance,
      required this.energy, required this.onApply});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF2a2a44),
      child: ListTile(
        title: Text(offer.title,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        subtitle: Text('${offer.company} · \$${offer.salary}/día · '
            '${(chance * 100).round()}% de éxito',
            style: const TextStyle(color: Colors.white70)),
        trailing: IconButton(
          icon: const Icon(Icons.send, color: Color(0xFF00F0FF)),
          tooltip: energy < 1 ? 'Sin energía' : 'Postular (1 ⚡)',
          onPressed: energy < 1 ? null : onApply,
        ),
      ),
    );
  }
}
```

- [ ] **Step 5: Refactorizar GameScreenRPG como orquestador**

Reescribir `lib/features/game/game_screen_rpg.dart` (mantiene el mundo; añade HUD + paneles). El diálogo de registrar ingreso se reutiliza (adaptado a `SavingsService.recordIncome`):

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models.dart';
import '../../core/services/job_service.dart';
import '../savings/savings_service.dart';
import 'rpg_world_3d.dart';
import 'widgets/hud_overlay.dart';
import 'widgets/job_panel.dart';

class GameScreenRPG extends StatelessWidget {
  const GameScreenRPG({super.key});

  void _registerIncome(BuildContext context, SavingsService savings) {
    final amountController = TextEditingController();
    final descController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        title: const Text('💰 Registrar ingreso',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Monto ($)',
                labelStyle: const TextStyle(color: Colors.white70),
                prefixIcon:
                    const Icon(Icons.attach_money, color: Color(0xFF00F0FF)),
                enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white24)),
                focusedBorder: OutlineInputBorder(
                    borderSide: const BorderSide(color: Color(0xFF00F0FF))),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: descController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Descripción (opcional)',
                labelStyle: const TextStyle(color: Colors.white70),
                prefixIcon: const Icon(Icons.note, color: Color(0xFF00F0FF)),
                enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white24)),
                focusedBorder: OutlineInputBorder(
                    borderSide: const BorderSide(color: Color(0xFF00F0FF))),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar',
                  style: TextStyle(color: Colors.white70))),
          ElevatedButton(
            onPressed: () {
              final amount = int.tryParse(amountController.text) ?? 0;
              if (amount > 0) {
                Navigator.pop(ctx);
                savings.recordIncome(amount, descController.text);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('💰 +${savings.calculateXP(amount).toInt()} XP'),
                    backgroundColor: const Color(0xFF00F0FF),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00F0FF),
                foregroundColor: Colors.black),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  void _showPanel(BuildContext context, Widget panel) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => panel,
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<UserProgress>();
    final savings = context.watch<SavingsService>();
    final jobService = JobService(progress);

    return Scaffold(
      body: Stack(
        children: [
          RpgWorld3D(progress: progress),
          HudOverlay(
            progress: progress,
            onRegisterIncome: () => _registerIncome(context, savings),
            onOpenJobs: () => _showPanel(context, JobPanel(
                progress: progress, jobService: jobService)),
            onOpenEducation: () {},
            onOpenBank: () {},
            onOpenBusiness: () {},
            onOpenCv: () {},
          ),
        ],
      ),
    );
  }
}
```

Nota: los callbacks de educación/banco/negocio/CV se conectan en las tareas correspondientes (11, 15, 16).

- [ ] **Step 6: Actualizar rpg_world_3d.dart** para que no use `onBuild` (quitar el parámetro `onBuild` y el `_showBuildMenu` si rompe) — mantener el mundo mínimo compilable:

En `lib/features/game/rpg_world_3d.dart`, cambiar el ctor:

```dart
class RpgWorld3D extends StatefulWidget {
  final UserProgress progress;
  const RpgWorld3D({super.key, required this.progress});
  ...
}
```

y eliminar `_showBuildMenu`, `_buildOption` y las llamadas a `widget.onBuild`. Mantener el botón FAB eliminado (el HUD ahora tiene las acciones). Si `buildings`/`trees` siguen referenciados por el painter, mantenerlos.

- [ ] **Step 7: Verificar**

```bash
/usr/local/bin/flutter analyze
/usr/local/bin/flutter test
```

Expected: sin errores; tests PASS (puede quedar el aviso de widget sin probar en job_panel_test si el finder no coincide — ajustar el finder al icono `Icons.send` si hace falta).

- [ ] **Step 8: Commit**

```bash
git add lib/features/game/ test/features/job_panel_test.dart
git commit -m "feat: game HUD and job panel"
```

---

## FASE 3 — EDUCACIÓN Y CV

### Task 10: EducationService completo

**Files:**
- Modify: `lib/core/services/education_service.dart` (reemplaza el stub)
- Test: `test/core/services/education_service_test.dart`

**Interfaces:**
- Consumes: `UserProgress`, `CourseCatalog`.
- Produces:
  - `class EducationService { EducationService(this.progress); bool enroll(Course course); void advanceCourses(int days); bool accelerate(Course course); }`
  - `enroll` gasta `course.price` (si hay cash) y añade el curso con `remainingDays = durationDays`.
  - `advanceCourses(days)` reduce `remainingDays`; al llegar ≤ 0 completa (quita de lista, añade `skill` al CV, `addXP(50)`).
  - `accelerate` cuesta 5 ⚡ y reduce 1 día.

- [ ] **Step 1: Escribir el test que falla**

Create `test/core/services/education_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/catalog.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/core/services/education_service.dart';

void main() {
  test('enroll gasta el precio y añade curso en progreso', () {
    final p = UserProgress()..recordIncome(1000);
    final s = EducationService(p);
    final excel = CourseCatalog.all.firstWhere((c) => c.id == 'excel');
    final ok = s.enroll(excel);
    expect(ok, isTrue);
    expect(p.cash, 1000 - excel.price);
    expect(p.coursesInProgress.length, 1);
    expect(p.coursesInProgress.single.remainingDays, excel.durationDays);
  });

  test('enroll falla sin dinero', () {
    final p = UserProgress();
    final s = EducationService(p);
    final excel = CourseCatalog.all.firstWhere((c) => c.id == 'excel');
    expect(s.enroll(excel), isFalse);
    expect(p.coursesInProgress, isEmpty);
  });

  test('advanceCourses completa y añade skill al CV', () {
    final p = UserProgress()..recordIncome(1000);
    final s = EducationService(p);
    final excel = CourseCatalog.all.firstWhere((c) => c.id == 'excel');
    s.enroll(excel);
    s.advanceCourses(excel.durationDays);
    expect(p.coursesInProgress, isEmpty);
    expect(p.skills, contains('informatica_basica'));
    expect(p.currentXP, 50);
  });

  test('accelerate cuesta energía', () {
    final p = UserProgress()..recordIncome(1000);
    final s = EducationService(p);
    final excel = CourseCatalog.all.firstWhere((c) => c.id == 'excel');
    s.enroll(excel);
    final before = p.coursesInProgress.single.remainingDays;
    final ok = s.accelerate(p.coursesInProgress.single);
    expect(ok, isTrue);
    expect(p.energy, p.energyMax - 5);
    expect(p.coursesInProgress.single.remainingDays, before - 1);
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/core/services/education_service_test.dart
```

Expected: FAIL (`enroll` no existe).

- [ ] **Step 3: Implementar**

Reemplazar `lib/core/services/education_service.dart`:

```dart
import '../models.dart';

class EducationService {
  final UserProgress progress;
  EducationService(this.progress);

  bool enroll(Course course) {
    if (progress.cash < course.price) return false;
    progress.spend(course.price);
    progress.coursesInProgress.add(Course(
      id: course.id,
      title: course.title,
      price: course.price,
      durationDays: course.durationDays,
      skill: course.skill,
    ));
    progress.notifyListeners();
    return true;
  }

  void advanceCourses(int days) {
    for (final c in progress.coursesInProgress.toList()) {
      c.remainingDays -= days;
      if (c.remainingDays <= 0) {
        _complete(c);
      }
    }
    progress.notifyListeners();
  }

  bool accelerate(Course course) {
    if (progress.energy < 5) return false;
    progress.energy -= 5;
    course.remainingDays -= 1;
    if (course.remainingDays <= 0) _complete(course);
    progress.notifyListeners();
    return true;
  }

  void _complete(Course course) {
    progress.coursesInProgress.removeWhere((c) => c.id == course.id);
    if (!progress.skills.contains(course.skill)) {
      progress.skills.add(course.skill);
      progress.addXP(50);
    }
  }
}
```

- [ ] **Step 4: Correr y verificar que pasa**

```bash
/usr/local/bin/flutter test test/core/services/education_service_test.dart
```

Expected: PASS. Confirmar que `time_service_test` sigue PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/education_service.dart test/core/services/education_service_test.dart
git commit -m "feat: courses, skills and CV"
```

---

### Task 11: Paneles de educación y CV (UI)

**Files:**
- Create: `lib/features/game/widgets/education_panel.dart`
- Create: `lib/features/game/widgets/cv_panel.dart`
- Modify: `lib/features/game/game_screen_rpg.dart` (conectar onOpenEducation y onOpenCv)
- Test: `test/features/education_panel_test.dart`

**Interfaces:**
- Consumes: `UserProgress`, `EducationService`, `CourseCatalog`.
- Produces:
  - `EducationPanel({required UserProgress progress, required EducationService educationService})` — lista cursos (precio, días), botón inscribir; cursos en curso con botón acelerar.
  - `CvPanel({required UserProgress progress})` — skills, experiencia, negocio.
  - `GameScreenRPG._showPanel` reutilizado; `HudOverlay` callbacks conectados.

- [ ] **Step 1: Escribir el test que falla**

Create `test/features/education_panel_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/core/services/education_service.dart';
import 'package:flowi/features/game/widgets/education_panel.dart';

void main() {
  testWidgets('EducationPanel lista cursos', (tester) async {
    final p = UserProgress()..recordIncome(5000);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: EducationPanel(
            progress: p, educationService: EducationService(p)),
      ),
    ));
    expect(find.byIcon(Icons.school), findsWidgets);
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/features/education_panel_test.dart
```

Expected: FAIL (no existe).

- [ ] **Step 3: Implementar EducationPanel**

Create `lib/features/game/widgets/education_panel.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/catalog.dart';
import '../../../core/models.dart';
import '../../../core/services/education_service.dart';

class EducationPanel extends StatefulWidget {
  final UserProgress progress;
  final EducationService educationService;
  const EducationPanel({super.key, required this.progress, required this.educationService});

  @override
  State<EducationPanel> createState() => _EducationPanelState();
}

class _EducationPanelState extends State<EducationPanel> {
  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (context, scrollController) => Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Color(0xFF1a1a2e),
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('🎓 EDUCACIÓN', style: GoogleFonts.orbitron(
                fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 8),
            if (p.coursesInProgress.isNotEmpty) ...[
              Text('Cursos en curso:', style: const TextStyle(color: Colors.white70)),
              for (final c in p.coursesInProgress)
                ListTile(
                  title: Text(c.title, style: const TextStyle(color: Colors.white)),
                  subtitle: Text('${c.remainingDays} días restantes',
                      style: const TextStyle(color: Colors.white70)),
                  trailing: TextButton(
                    onPressed: p.energy >= 5
                        ? () => setState(() => widget.educationService.accelerate(c))
                        : null,
                    child: const Text('Acelerar (5⚡)',
                        style: TextStyle(color: Color(0xFF00F0FF))),
                  ),
                ),
              const Divider(color: Colors.white24),
            ],
            Expanded(
              child: ListView(
                controller: scrollController,
                children: [
                  for (final course in CourseCatalog.all)
                    ListTile(
                      leading: const Icon(Icons.school, color: Color(0xFF00F0FF)),
                      title: Text(course.title,
                          style: const TextStyle(color: Colors.white)),
                      subtitle: Text(
                          '\$${course.price} · ${course.durationDays} días · '
                          '+${course.skill}',
                          style: const TextStyle(color: Colors.white70)),
                      trailing: p.skills.contains(course.skill)
                          ? const Icon(Icons.check_circle, color: Colors.green)
                          : ElevatedButton(
                              onPressed: p.cash >= course.price
                                  ? () {
                                      final ok = widget.educationService
                                          .enroll(course);
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(ok
                                              ? '📚 Inscrito en ${course.title}'
                                              : '❌ Fondos insuficientes'),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                      setState(() {});
                                    }
                                  : null,
                              child: const Text('Inscribir'),
                            ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Implementar CvPanel**

Create `lib/features/game/widgets/cv_panel.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models.dart';

class CvPanel extends StatelessWidget {
  final UserProgress progress;
  const CvPanel({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final p = progress;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (context, scrollController) => Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Color(0xFF1a1a2e),
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('📄 CURRÍCULUM', style: GoogleFonts.orbitron(
                fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 8),
            Text('${p.displayName} · ${p.age} años',
                style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            Text('HABILIDADES', style: GoogleFonts.rajdhani(
                fontSize: 14, color: const Color(0xFF00F0FF))),
            const SizedBox(height: 4),
            Text(p.skills.isEmpty
                ? 'Aún no tienes habilidades. Estudia un curso.'
                : p.skills.join(' · '),
                style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 12),
            Text('EXPERIENCIA', style: GoogleFonts.rajdhani(
                fontSize: 14, color: const Color(0xFF00F0FF))),
            const SizedBox(height: 4),
            Text(p.experience.isEmpty
                ? 'Sin experiencia laboral aún.'
                : p.experience.join(' · '),
                style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 12),
            Text('NEGOCIOS', style: GoogleFonts.rajdhani(
                fontSize: 14, color: const Color(0xFF00F0FF))),
            const SizedBox(height: 4),
            Text(p.businesses.isEmpty
                ? 'Sin negocios.'
                : p.businesses.map((b) => b.name).join(' · '),
                style: const TextStyle(color: Colors.white)),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 5: Conectar en GameScreenRPG**

En `game_screen_rpg.dart`, importar `education_service.dart`, `education_panel.dart`, `cv_panel.dart`, `catalog.dart` y conectar callbacks:

```dart
onOpenEducation: () => _showPanel(context, EducationPanel(
    progress: progress, educationService: EducationService(progress))),
onOpenCv: () => _showPanel(context, CvPanel(progress: progress)),
```

- [ ] **Step 6: Correr tests**

```bash
/usr/local/bin/flutter test
```

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add lib/features/game/widgets/education_panel.dart lib/features/game/widgets/cv_panel.dart lib/features/game/game_screen_rpg.dart test/features/education_panel_test.dart
git commit -m "feat: education and CV panels"
```

---

### Task 12: Ofertas según CV (mejores trabajos desbloqueados)

**Files:**
- Modify: `lib/core/services/job_service.dart`
- Modify: `lib/core/catalog.dart` (no cambios; la lógica ya filtra por nivel)
- Test: `test/core/services/job_service_test.dart` (añadir caso)

**Interfaces:**
- Consumes: Task 7.
- Produces: `generateOffers` prioriza ofertas que el CV puede lograr: se usa `applyChance` como peso de muestreo (sin cambios de firma). Además, si el jugador tiene el empleo actual, la oferta con el mismo id no se repite.

- [ ] **Step 1: Añadir el test que falla**

Append a `test/core/services/job_service_test.dart`:

```dart
test('generateOffers no repite el empleo actual', () {
  final p = UserProgress()
    ..level = 5
    ..skills.addAll(['programacion', 'arquitectura'])
    ..jobId = 'desarrollador_senior';
  final s = JobService(p);
  final offers = s.generateOffers(count: 3, random: (max) => 0);
  expect(offers.any((o) => o.id == p.jobId), isFalse);
});
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/core/services/job_service_test.dart
```

Expected: FAIL (la oferta actual puede repetirse).

- [ ] **Step 3: Implementar el filtro**

En `lib/core/services/job_service.dart`, modificar `generateOffers`:

```dart
List<JobOffer> generateOffers({
  int count = 3,
  int Function(int max)? random,
}) {
  final pool = JobCatalog.all
      .where((j) => j.minLevel <= progress.level && j.id != progress.jobId)
      .toList();
  final rnd = random ?? (max) => Random().nextInt(max);
  pool.shuffle(_Rng(rnd));
  final result = pool.take(count).toList();
  progress.availableOffers = result;
  progress.notifyListeners();
  return result;
}
```

- [ ] **Step 4: Correr y verificar que pasa**

```bash
/usr/local/bin/flutter test test/core/services/job_service_test.dart
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/job_service.dart test/core/services/job_service_test.dart
git commit -m "feat: exclude current job from offers"
```

---

## FASE 4 — EMPRENDIMIENTO Y CRÉDITO

### Task 13: LoanService completo

**Files:**
- Modify: `lib/core/services/loan_service.dart` (reemplaza el stub)
- Test: `test/core/services/loan_service_test.dart`

**Interfaces:**
- Consumes: `UserProgress`.
- Produces:
  - `class LoanService { LoanService(this.progress); Loan requestLoan({required int amount, required int termDays, double interestRate}); void processPayments(); }`
  - `requestLoan` añade cash y registra el préstamo; `dailyPayment = ceil(amount*(1+rate)/term)`.
  - `processPayments`: por cada préstamo activo, si `remainingDays > 0` y hay cash → paga y decrementa; si no hay cash → `remainingDays++` (penalización por impago); si `remainingDays <= 0` → se retira de la lista.

- [ ] **Step 1: Escribir el test que falla**

Create `test/core/services/loan_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/core/services/loan_service.dart';

void main() {
  test('requestLoan entrega el dinero y crea pagos diarios', () {
    final p = UserProgress();
    final s = LoanService(p);
    final loan = s.requestLoan(amount: 1000, termDays: 10, interestRate: 0.2);
    expect(p.cash, 1000);
    expect(p.loans, hasLength(1));
    expect(loan.dailyPayment, (1000 * 1.2 / 10).ceil()); // 120
    expect(loan.remainingDays, 10);
  });

  test('processPayments descuenta el pago diario', () {
    final p = UserProgress()..recordIncome(5000);
    final s = LoanService(p);
    s.requestLoan(amount: 1000, termDays: 10, interestRate: 0.2);
    final cashBefore = p.cash;
    s.processPayments();
    expect(p.cash, cashBefore - 120);
    expect(p.loans.single.remainingDays, 9);
  });

  test('impago aumenta los días restantes', () {
    final p = UserProgress();
    final s = LoanService(p);
    s.requestLoan(amount: 1000, termDays: 10, interestRate: 0.2);
    s.processPayments();
    expect(p.cash, 1000);
    expect(p.loans.single.remainingDays, 11);
  });

  test('préstamo pagado se elimina', () {
    final p = UserProgress()..recordIncome(5000);
    final s = LoanService(p);
    s.requestLoan(amount: 1000, termDays: 10, interestRate: 0.2);
    for (var i = 0; i < 12; i++) {
      s.processPayments();
      p.recordIncome(200);
    }
    expect(p.loans, isEmpty);
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/core/services/loan_service_test.dart
```

Expected: FAIL (stub sin métodos).

- [ ] **Step 3: Implementar**

Reemplazar `lib/core/services/loan_service.dart`:

```dart
import 'dart:math';
import '../models.dart';

class LoanService {
  final UserProgress progress;
  LoanService(this.progress);

  Loan requestLoan({
    required int amount,
    required int termDays,
    double interestRate = 0.2,
  }) {
    final dailyPayment =
        (amount * (1 + interestRate) / termDays).ceil();
    final loan = Loan(
      id: 'loan-${DateTime.now().millisecondsSinceEpoch}',
      amount: amount,
      interestRate: interestRate,
      termDays: termDays,
      dailyPayment: dailyPayment,
    );
    progress.cash += amount;
    progress.loans.add(loan);
    progress.notifyListeners();
    return loan;
  }

  void processPayments() {
    for (final loan in progress.loans.toList()) {
      if (loan.remainingDays <= 0) {
        progress.loans.remove(loan);
        continue;
      }
      if (progress.cash >= loan.dailyPayment) {
        progress.cash -= loan.dailyPayment;
        loan.remainingDays--;
      } else {
        loan.remainingDays++;
      }
    }
    progress.notifyListeners();
  }
}
```

- [ ] **Step 4: Correr y verificar que pasa**

```bash
/usr/local/bin/flutter test test/core/services/loan_service_test.dart
/usr/local/bin/flutter test test/core/services/time_service_test.dart
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/loan_service.dart test/core/services/loan_service_test.dart
git commit -m "feat: loans with daily payments"
```

---

### Task 14: BusinessService (emprendimiento)

**Files:**
- Create: `lib/core/services/business_service.dart`
- Test: `test/core/services/business_service_test.dart`

**Interfaces:**
- Consumes: `UserProgress`, `BusinessCatalog`.
- Produces:
  - `class BusinessService { BusinessService(this.progress); bool canStart(Business b); bool start(Business b); }`
  - `canStart`: `cash >= investment` y todas las `requiredSkills` presentes.
  - `start`: si `canStart`, gasta la inversión y añade el negocio.

- [ ] **Step 1: Escribir el test que falla**

Create `test/core/services/business_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/catalog.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/core/services/business_service.dart';

void main() {
  test('canStart exige dinero y habilidades', () {
    final p = UserProgress()..recordIncome(3000);
    final s = BusinessService(p);
    final truck = BusinessCatalog.all.firstWhere((b) => b.id == 'food_truck');
    final online = BusinessCatalog.all.firstWhere((b) => b.id == 'tienda_online');
    expect(s.canStart(truck), isTrue);
    expect(s.canStart(online), isFalse); // falta marketing
  });

  test('start invierte dinero y añade el negocio', () {
    final p = UserProgress()
      ..recordIncome(6000)
      ..skills.add('marketing');
    final s = BusinessService(p);
    final online = BusinessCatalog.all.firstWhere((b) => b.id == 'tienda_online');
    final ok = s.start(online);
    expect(ok, isTrue);
    expect(p.cash, 1000);
    expect(p.businesses.single.id, 'tienda_online');
  });

  test('start falla sin dinero suficiente', () {
    final p = UserProgress();
    final s = BusinessService(p);
    final truck = BusinessCatalog.all.firstWhere((b) => b.id == 'food_truck');
    expect(s.start(truck), isFalse);
    expect(p.businesses, isEmpty);
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/core/services/business_service_test.dart
```

Expected: FAIL (no existe).

- [ ] **Step 3: Implementar**

Create `lib/core/services/business_service.dart`:

```dart
import '../models.dart';

class BusinessService {
  final UserProgress progress;
  BusinessService(this.progress);

  bool canStart(Business b) =>
      progress.cash >= b.investment &&
      b.requiredSkills.every(progress.skills.contains);

  bool start(Business b) {
    if (!canStart(b)) return false;
    progress.spend(b.investment);
    progress.businesses.add(b);
    progress.notifyListeners();
    return true;
  }
}
```

- [ ] **Step 4: Correr y verificar que pasa**

```bash
/usr/local/bin/flutter test test/core/services/business_service_test.dart
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/business_service.dart test/core/services/business_service_test.dart
git commit -m "feat: business / entrepreneurship"
```

---

### Task 15: Paneles de banco y negocio (UI)

**Files:**
- Create: `lib/features/game/widgets/bank_panel.dart`
- Create: `lib/features/game/widgets/business_panel.dart`
- Modify: `lib/features/game/game_screen_rpg.dart` (conectar callbacks)
- Test: `test/features/bank_panel_test.dart`

**Interfaces:**
- Consumes: `UserProgress`, `LoanService`, `BusinessService`, `BusinessCatalog`.
- Produces:
  - `BankPanel({required UserProgress progress, required LoanService loanService})` — solicitar préstamo (monto/plazo) + lista de préstamos activos con pago diario.
  - `BusinessPanel({required UserProgress progress, required BusinessService businessService})` — lista negocios del catálogo con requisitos + botón invertir; muestra negocios propios.

- [ ] **Step 1: Escribir el test que falla**

Create `test/features/bank_panel_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/core/services/loan_service.dart';
import 'package:flowi/features/game/widgets/bank_panel.dart';

void main() {
  testWidgets('BankPanel permite solicitar préstamo', (tester) async {
    final p = UserProgress();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: BankPanel(progress: p, loanService: LoanService(p)),
      ),
    ));
    await tester.tap(find.text('SOLICITAR'));
    await tester.pump();
    expect(p.loans, isNotEmpty);
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/features/bank_panel_test.dart
```

Expected: FAIL (no existe).

- [ ] **Step 3: Implementar BankPanel**

Create `lib/features/game/widgets/bank_panel.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models.dart';
import '../../../core/services/loan_service.dart';

class BankPanel extends StatefulWidget {
  final UserProgress progress;
  final LoanService loanService;
  const BankPanel({super.key, required this.progress, required this.loanService});

  @override
  State<BankPanel> createState() => _BankPanelState();
}

class _BankPanelState extends State<BankPanel> {
  final _amount = TextEditingController(text: '1000');
  final _term = TextEditingController(text: '10');

  @override
  void dispose() {
    _amount.dispose();
    _term.dispose();
    super.dispose();
  }

  void _request() {
    final amount = int.tryParse(_amount.text) ?? 0;
    final term = int.tryParse(_term.text) ?? 0;
    if (amount <= 0 || term <= 0) return;
    widget.loanService.requestLoan(amount: amount, termDays: term);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('🏦 Préstamo de \$$amount aprobado'),
      behavior: SnackBarBehavior.floating,
    ));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (context, scrollController) => Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Color(0xFF1a1a2e),
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('🏦 BANCO', style: GoogleFonts.orbitron(
                fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Monto (\$)',
                      labelStyle: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _term,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Plazo (días)',
                      labelStyle: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _request,
                child: const Text('SOLICITAR',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 16),
            Text('Préstamos activos:',
                style: const TextStyle(color: Colors.white70)),
            Expanded(
              child: ListView(
                controller: scrollController,
                children: [
                  if (p.loans.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Sin préstamos activos.',
                          style: TextStyle(color: Colors.white54)),
                    ),
                  for (final loan in p.loans)
                    ListTile(
                      title: Text('\$${loan.amount}',
                          style: const TextStyle(color: Colors.white)),
                      subtitle: Text(
                          'Pago \$${loan.dailyPayment}/día · '
                          '${loan.remainingDays} días restantes',
                          style: const TextStyle(color: Colors.white70)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Implementar BusinessPanel**

Create `lib/features/game/widgets/business_panel.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/catalog.dart';
import '../../../core/models.dart';
import '../../../core/services/business_service.dart';

class BusinessPanel extends StatefulWidget {
  final UserProgress progress;
  final BusinessService businessService;
  const BusinessPanel({super.key, required this.progress, required this.businessService});

  @override
  State<BusinessPanel> createState() => _BusinessPanelState();
}

class _BusinessPanelState extends State<BusinessPanel> {
  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (context, scrollController) => Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Color(0xFF1a1a2e),
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('💼 EMPRENDER', style: GoogleFonts.orbitron(
                fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 8),
            if (p.businesses.isNotEmpty) ...[
              Text('Tus negocios:',
                  style: const TextStyle(color: Colors.white70)),
              for (final b in p.businesses)
                ListTile(
                  leading: const Icon(Icons.storefront, color: Colors.green),
                  title: Text(b.name, style: const TextStyle(color: Colors.white)),
                  subtitle: Text('\$${b.dailyIncome}/día',
                      style: const TextStyle(color: Colors.white70)),
                ),
              const Divider(color: Colors.white24),
            ],
            Expanded(
              child: ListView(
                controller: scrollController,
                children: [
                  for (final b in BusinessCatalog.all)
                    if (!p.businesses.any((x) => x.id == b.id))
                      _BusinessTile(
                        business: b,
                        affordable: p.cash >= b.investment,
                        canStart: widget.businessService.canStart(b),
                        onStart: () {
                          final ok = widget.businessService.start(b);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(ok
                                ? '🚀 ¡Negocio creado: ${b.name}!'
                                : '❌ No cumples los requisitos'),
                            behavior: SnackBarBehavior.floating,
                          ));
                          setState(() {});
                        },
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BusinessTile extends StatelessWidget {
  final Business business;
  final bool affordable;
  final bool canStart;
  final VoidCallback onStart;

  const _BusinessTile({required this.business, required this.affordable,
      required this.canStart, required this.onStart});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.storefront, color: Color(0xFF00F0FF)),
      title: Text(business.name, style: const TextStyle(color: Colors.white)),
      subtitle: Text(
        'Inversión \$${business.investment} · \$${business.dailyIncome}/día'
        '${business.requiredSkills.isEmpty ? '' : ' · requiere: ${business.requiredSkills.join(', ')}'}',
        style: const TextStyle(color: Colors.white70),
      ),
      trailing: ElevatedButton(
        onPressed: canStart ? onStart : null,
        child: Text(affordable ? 'Invertir' : 'Fondos insuf.'),
      ),
    );
  }
}
```

- [ ] **Step 5: Conectar en GameScreenRPG**

En `game_screen_rpg.dart`:

```dart
import '../../core/services/business_service.dart';
import '../../core/services/loan_service.dart';
import 'widgets/bank_panel.dart';
import 'widgets/business_panel.dart';
```

y callbacks:

```dart
onOpenBank: () => _showPanel(context,
    BankPanel(progress: progress, loanService: LoanService(progress))),
onOpenBusiness: () => _showPanel(context,
    BusinessPanel(progress: progress,
        businessService: BusinessService(progress))),
```

- [ ] **Step 6: Correr tests**

```bash
/usr/local/bin/flutter test
```

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add lib/features/game/widgets/bank_panel.dart lib/features/game/widgets/business_panel.dart lib/features/game/game_screen_rpg.dart test/features/bank_panel_test.dart
git commit -m "feat: bank and business panels"
```

---

## FASE 5 — MUNDO VISUAL Y PULIDO

### Task 16: Distritos interactivos en el mundo isométrico

**Files:**
- Modify: `lib/features/game/rpg_world_3d.dart`
- Modify: `lib/features/game/game_screen_rpg.dart` (pasar callbacks al mundo)

**Interfaces:**
- Consumes: `RpgWorld3D` (Task 1/9).
- Produces:
  - `RpgWorld3D({required UserProgress progress, required void Function(String district) onDistrictTap})` — dibuja edificios de distrito (Hogar, Empleo, Educación, Banco, Negocio) en posiciones fijas del mundo; al tap, `onDistrictTap(district)`.
  - El painter añade `district` al `_drawBuilding` vía colores distintos.
  - `GameScreenRPG` abre el panel correspondiente según el distrito.

- [ ] **Step 1: Verificar test existente**

```bash
/usr/local/bin/flutter test test/core/models_test.dart
```

Expected: PASS (sin cambios aún).

- [ ] **Step 2: Implementar distritos en el mundo**

En `lib/features/game/rpg_world_3d.dart`:

1. Añadir al ctor: `required this.onDistrictTap` con `final void Function(String district) onDistrictTap;`.

2. Añadir lista de distritos:

```dart
final List<Map<String, dynamic>> districts = [
  {'name': 'hogar', 'x': 0.0, 'y': 0.0, 'color': const Color(0xFF6C63FF)},
  {'name': 'empleo', 'x': 4.0, 'y': 0.0, 'color': const Color(0xFF00F0FF)},
  {'name': 'educacion', 'x': -4.0, 'y': 0.0, 'color': const Color(0xFFFF00FF)},
  {'name': 'banco', 'x': 0.0, 'y': 4.0, 'color': const Color(0xFFFFAA00)},
  {'name': 'negocio', 'x': 0.0, 'y': -4.0, 'color': const Color(0xFF22C55E)},
];
```

3. En `build`, envolver el `CustomPaint` en un `GestureDetector` con `onTapUp` que convierta la posición tocada a coordenadas de mundo y abra el distrito más cercano (radio < tileSize):

```dart
GestureDetector(
  onTapUp: (details) {
    const tileSize = 30.0;
    final centerX = MediaQuery.of(context).size.width / 2;
    final centerY = MediaQuery.of(context).size.height / 2 + 100;
    final wx = (details.localPosition.dx - centerX) / (tileSize * 2) + playerX;
    final wy = (details.localPosition.dy - centerY) / tileSize + playerY;
    Map<String, dynamic>? nearest;
    var bestDist = tileSize * 2;
    for (final d in districts) {
      final dx = (d['x'] as double) - wx;
      final dy = (d['y'] as double) - wy;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist < bestDist) {
        bestDist = dist;
        nearest = d;
      }
    }
    if (nearest != null) widget.onDistrictTap(nearest['name'] as String);
  },
  child: CustomPaint(...),
)
```

4. En el painter, aceptar `districts` y dibujarlos con `_drawBuilding` (colores por distrito) antes de los edificios del jugador.

5. En `GameScreenRPG`, pasar `onDistrictTap`:

```dart
RpgWorld3D(
  progress: progress,
  onDistrictTap: (district) {
    switch (district) {
      case 'empleo':
        _showPanel(context, JobPanel(progress: progress, jobService: jobService));
      case 'educacion':
        _showPanel(context, EducationPanel(progress: progress,
            educationService: EducationService(progress)));
      case 'banco':
        _showPanel(context, BankPanel(progress: progress,
            loanService: LoanService(progress)));
      case 'negocio':
        _showPanel(context, BusinessPanel(progress: progress,
            businessService: BusinessService(progress)));
      case 'hogar':
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('🏠 Tu hogar. Mejóralo construyendo (próximamente)'),
            behavior: SnackBarBehavior.floating));
    }
  },
)
```

- [ ] **Step 3: Correr análisis y tests**

```bash
/usr/local/bin/flutter analyze
/usr/local/bin/flutter test
```

Expected: sin errores; tests PASS.

- [ ] **Step 4: Commit**

```bash
git add lib/features/game/rpg_world_3d.dart lib/features/game/game_screen_rpg.dart
git commit -m "feat: interactive districts in isometric world"
```

---

### Task 17: Logros y toasts

**Files:**
- Create: `lib/core/services/achievement_service.dart`
- Create: `lib/features/game/widgets/achievement_toast.dart`
- Modify: `lib/features/game/game_screen_rpg.dart` (llamar `check()` tras acciones y mostrar toasts)
- Test: `test/core/services/achievement_service_test.dart`

**Interfaces:**
- Consumes: `UserProgress`.
- Produces:
  - `class AchievementService { AchievementService(this.progress); List<String> check(); }` — devuelve IDs recién desbloqueados.
  - IDs: `first_income`, `first_job`, `first_course`, `first_business`, `first_loan`, `streak_3`, `streak_7`, `save_1000`, `level_3`.
  - `AchievementToast.show(BuildContext, String id)` — snackbar flotante con el logro.

- [ ] **Step 1: Escribir el test que falla**

Create `test/core/services/achievement_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flowi/core/models.dart';
import 'package:flowi/core/services/achievement_service.dart';

void main() {
  test('check desbloquea logros según estado', () {
    final p = UserProgress()
      ..recordIncome(1000)
      ..loginStreak = 3;
    final s = AchievementService(p);
    final unlocked = s.check();
    expect(unlocked, contains('first_income'));
    expect(unlocked, contains('save_1000'));
    expect(unlocked, contains('streak_3'));
    expect(p.unlockedAchievements, isNotEmpty);
  });

  test('check no repite logros ya desbloqueados', () {
    final p = UserProgress()
      ..recordIncome(1000)
      ..unlockedAchievements.add('first_income');
    final s = AchievementService(p);
    final unlocked = s.check();
    expect(unlocked, isNot(contains('first_income')));
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

```bash
/usr/local/bin/flutter test test/core/services/achievement_service_test.dart
```

Expected: FAIL (no existe).

- [ ] **Step 3: Implementar AchievementService**

Create `lib/core/services/achievement_service.dart`:

```dart
import '../models.dart';

class AchievementService {
  final UserProgress progress;
  AchievementService(this.progress);

  static const Map<String, String> names = {
    'first_income': 'Primer ingreso 💰',
    'first_job': 'Primer empleo 💼',
    'first_course': 'Primer curso 🎓',
    'first_business': 'Primer negocio 🚀',
    'first_loan': 'Primer préstamo 🏦',
    'streak_3': 'Racha de 3 días 🔥',
    'streak_7': 'Racha de 7 días 🔥🔥',
    'save_1000': 'Ahorró $1000 🏆',
    'level_3': 'Nivel 3 ⭐',
  };

  List<String> check() {
    final newOnes = <String>[];
    void unlock(String id) {
      if (!progress.unlockedAchievements.contains(id)) {
        progress.unlockedAchievements.add(id);
        newOnes.add(id);
      }
    }

    if (progress.totalSavings > 0) unlock('first_income');
    if (progress.jobId != null) unlock('first_job');
    if (progress.skills.isNotEmpty) unlock('first_course');
    if (progress.businesses.isNotEmpty) unlock('first_business');
    if (progress.loans.isNotEmpty) unlock('first_loan');
    if (progress.loginStreak >= 3) unlock('streak_3');
    if (progress.loginStreak >= 7) unlock('streak_7');
    if (progress.totalSavings >= 1000) unlock('save_1000');
    if (progress.level >= 3) unlock('level_3');

    if (newOnes.isNotEmpty) progress.notifyListeners();
    return newOnes;
  }
}
```

- [ ] **Step 4: Implementar el toast**

Create `lib/features/game/widgets/achievement_toast.dart`:

```dart
import 'package:flutter/material.dart';
import '../../../core/services/achievement_service.dart';

class AchievementToast {
  static void show(BuildContext context, String id) {
    final name = AchievementService.names[id] ?? id;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 2),
      content: Text('🏅 LOGRO: $name'),
      backgroundColor: const Color(0xFF00F0FF),
      behavior: SnackBarBehavior.floating,
    ));
  }
}
```

- [ ] **Step 5: Conectar en GameScreenRPG**

En `game_screen_rpg.dart`, tras acciones que puedan desbloquear logros, llamar a `AchievementService(progress).check()` y mostrar toasts. Crear un helper:

```dart
void _checkAchievements(BuildContext context, UserProgress progress) {
  final unlocked = AchievementService(progress).check();
  for (final id in unlocked) {
    AchievementToast.show(context, id);
  }
}
```

Llamarlo tras: registrar ingreso, aplicar a empleo (tras `jobService.apply` en el panel), inscribirse a curso, crear negocio, solicitar préstamo. Para los paneles que son widgets independientes, añadir la llamada dentro del propio panel (job_panel `_apply`, education_panel `enroll`, business_panel `start`, bank_panel `_request`): importar `achievement_service.dart` y tras la acción hacer:

```dart
final unlocked = AchievementService(widget.progress).check();
for (final id in unlocked) {
  if (mounted) AchievementToast.show(context, id);
}
```

- [ ] **Step 6: Correr tests**

```bash
/usr/local/bin/flutter test
```

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add lib/core/services/achievement_service.dart lib/features/game/widgets/achievement_toast.dart lib/features/game/widgets/job_panel.dart lib/features/game/widgets/education_panel.dart lib/features/game/widgets/business_panel.dart lib/features/game/widgets/bank_panel.dart lib/features/game/game_screen_rpg.dart test/core/services/achievement_service_test.dart
git commit -m "feat: achievements and toasts"
```

---

### Task 18: Bonus diario y energía (UI)

**Files:**
- Modify: `lib/features/game/game_screen_rpg.dart`
- Modify: `lib/core/services/time_service.dart` (si aplica)
- Create: `lib/features/game/widgets/daily_bonus_dialog.dart`
- Test: `test/core/services/time_service_test.dart` (caso extra)

**Interfaces:**
- Consumes: `TimeService` (Task 8).
- Produces:
  - `DailyBonusDialog({required int amount, required VoidCallback onClaim})` — dialogo "Bonus diario".
  - `GameScreenRPG.initState`-equivalente: en `build` (Stateless) no hay; se conecta desde `main.dart`/`AuthWrapper`: al entrar al juego, si `daysSinceLastLogin(now) >= 1`, procesar ticks y mostrar bonus.

- [ ] **Step 1: Añadir test que falla**

Append a `test/core/services/time_service_test.dart`:

```dart
test('nextBonus crece con la racha hasta tope', () {
  final p = UserProgress();
  final t = TimeService(p);
  expect(t.nextBonus(), 50);
  p.loginStreak = 6;
  expect(t.nextBonus(), 350);
  p.loginStreak = 20;
  expect(t.nextBonus(), 350);
});
```

- [ ] **Step 2: Correr y verificar (test de regresión)**

```bash
/usr/local/bin/flutter test test/core/services/time_service_test.dart
```

Expected: PASS. (`nextBonus` ya existe en `TimeService` desde Task 8; este test protege su contrato. Si falla, revisar `nextBonus`.)

- [ ] **Step 3: Verificar nextBonus en TimeService**

Confirmar que `lib/core/services/time_service.dart` ya contiene (de Task 8):

```dart
int nextBonus() => 50 * (progress.loginStreak + 1).clamp(1, 7);
```

Si no existe, añadirlo a la clase. No duplicar el método.

- [ ] **Step 4: Crear el diálogo de bonus diario**

Create `lib/features/game/widgets/daily_bonus_dialog.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DailyBonusDialog extends StatelessWidget {
  final int amount;
  final VoidCallback onClaim;
  const DailyBonusDialog({super.key, required this.amount, required this.onClaim});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A1A2E),
      title: Text('🎁 BONUS DIARIO',
          style: GoogleFonts.orbitron(color: const Color(0xFF00F0FF))),
      content: Text('Tu segunda vida avanzó. Reclama \$$amount de bonus por tu racha.',
          style: const TextStyle(color: Colors.white70)),
      actions: [
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
            onClaim();
          },
          child: const Text('RECLAMAR',
              style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
```

- [ ] **Step 5: Conectar el avance diario en el flujo de entrada**

Modificar `lib/main.dart` (`_AuthWrapperState`): al cargar el progreso y antes de mostrar el juego, procesar el avance diario. Como `build` no puede hacer efectos colaterales de navigación fáciles, hacerlo en `loadProgress` + `WidgetsBinding.instance.addPostFrameCallback`:

```dart
if (!_loaded) {
  Future.microtask(() async {
    await authService.loadProgress(progress);
    authService.attachAutoSave(progress);
    final time = TimeService(progress);
    final now = DateTime.now();
    final days = time.daysSinceLastLogin(now);
    if (days >= 1) {
      for (var i = 0; i < days; i++) {
        time.applyDailyTick(now);
      }
      time.claimDailyBonus();
    }
    if (mounted) setState(() => _loaded = true);
  });
  ...
}
```

Nota: el SnackBar/diálogo de bonus se muestra la primera vez que se abre un panel o directamente en `GameScreenRPG` con `addPostFrameCallback` si `lastLoginDate` del día es distinta a hoy. Simplificación aceptada: el bonus se reclama automáticamente en el tick; el diálogo es opcional y se deja para polish posterior. Mantener el diálogo disponible pero no obligatorio.

- [ ] **Step 6: Correr tests**

```bash
/usr/local/bin/flutter test
```

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add lib/main.dart lib/core/services/time_service.dart lib/features/game/widgets/daily_bonus_dialog.dart test/core/services/time_service_test.dart
git commit -m "feat: daily bonus and login tick on entry"
```

---

### Task 19: Verificación final y pulido de avisos

**Files:**
- Modify: varios (eliminar `withOpacity` restantes, imports muertos, `print`).

**Interfaces:**
- Consumes: todo lo anterior.

- [ ] **Step 1: Limpiar avisos de withOpacity**

Reemplazar todas las ocurrencias restantes de `.withOpacity(` por `.withValues(alpha:` en `lib/`. Verificar con:

```bash
rg -n "withOpacity" lib/
```

Reemplazar cada una (ej. en `welcome_screen.dart:47`, `rpg_world_3d.dart`, `game_screen_rpg.dart`).

- [ ] **Step 2: Eliminar imports muertos y prints**

- `lib/core/firebase_options.dart:2` quitar `import 'package:flutter/foundation.dart'` (solo si no se usa `defaultTargetPlatform` — en la config web actual no se usa; si el analizador lo pide al compilar para múltiples plataformas, mantener).
- Reemplazar `print(` por `debugPrint(` o eliminar.

- [ ] **Step 3: Verificación completa**

```bash
/usr/local/bin/flutter analyze
/usr/local/bin/flutter test
```

Expected: `flutter analyze` con **0 issues**; `flutter test` con todos los tests PASS.

- [ ] **Step 4: Prueba manual (si hay credenciales Firebase web)**

```bash
/usr/local/bin/flutter run -d chrome
```

Flujo esperado: Welcome → crear personaje → mundo → ofertas de empleo → postular → cobrar al día siguiente → curso → CV → negocio/préstamo → logros.

- [ ] **Step 5: Commit**

```bash
git add -A
git commit -m "chore: final polish and clean analysis"
```

---

## Criterios de aceptación (v0.4.0)

- `flutter analyze`: 0 issues.
- `flutter test`: todos los tests PASS (models, catalog, savings, auth round-trip, create_character, job, time, education, loan, business, achievement, panels).
- Flujo jugable completo: crear personaje → ofertas → empleo → salario diario → curso → habilidad CV → mejores ofertas → negocio → préstamo → logros → progreso persistente en Firestore.
- Mundo isométrico con distritos interactivos y HUD con energía, racha y XP.

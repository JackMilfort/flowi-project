# Flowi — Segunda Vida: Diseño del juego

**Fecha:** 2026-08-15
**Versión:** 0.4.0
**Estado:** Aprobado para especificación

## 1. Concepto

Flowi deja de ser una app de ahorro para convertirse en una **simulación de vida**. El
jugador crea un personaje y vive una vida paralela dentro de un mundo isométrico:
consigue trabajo, estudia, construye su CV, recibe ofertas cada día, emprende y pide
préstamos. El ahorro es solo una pieza del tablero: el dinero es una **economía 100%
simulada** dentro del juego.

El mundo visual refleja esa vida (la casa del jugador, su negocio, su ciudad) y
funciona como escenario donde cada sistema de vida tiene representación.

## 2. Decisiones de diseño aprobadas

| Decisión | Elección |
|---|---|
| Pantalla principal | Solo el mundo RPG isométrico (se elimina GameScreenPremium) |
| Persistencia | Auto-guardado en Firestore (debounce 1s) + carga al iniciar |
| Construcción | Los edificios gastan ahorros, persisten, y recompensan con XP |
| Gamificación | Mantener fórmula XP actual + logros + metas visibles |
| Visión | Simulación de vida completa (trabajo, educación, negocio, crédito) |
| Tiempo | Híbrido: 1 día real = 1 día en el juego + avance acelerado con energía |
| Datos reales | Catálogo curado (roles salarios/cursos realistas) + plan de APIs futuras |
| Dinero | Economía 100% simulada (salarios, cursos, préstamos, negocios) |

## 3. Mundo visual (mapa isométrico)

El jugador camina por una ciudad con distritos interactivos:

- 🏠 **Hogar** (mejorable)
- 🏢 **Empleo** (ofertas y trabajo)
- 🎓 **Educación** (cursos)
- 🏦 **Banco** (préstamos)
- 💼 **Negocio** (si el jugador emprende)

Interacciones:
- Movimiento con WASD/flechas (teclado) y controles táctiles (móvil).
- Cada sistema se abre como **bottom sheet** con sus opciones.
- Cada edificio adquirido (hogar mejorado, negocio) aparece físicamente en la ciudad.

## 4. Sistemas de vida

### 4.1 Identidad
- Nombre, avatar (reutilizar CyberAvatar), edad.
- **CV** = lista de habilidades (de cursos completados) + experiencia (de trabajos).
- Nivel = reputación de vida (reutiliza XP/niveles existentes).

### 4.2 Economía simulada
- Cuenta con dinero simulado.
- Ingresos: salario, negocio.
- Egresos: cursos, inversiones, pagos de deudas.
- Ahorro = dinero acumulado sin gastar (base del totalSavings actual).

### 4.3 Trabajo
- Ofertas nuevas cada día (catálogo curado, ver §5).
- Postular → probabilidad según CV → oferta aceptada → empleo.
- Trabajar → cobrar salario (diario, según la regla del empleo).
- El CV (habilidades + experiencia) mejora las ofertas recibidas.

### 4.4 Educación
- Catálogo de cursos (precio, duración en días, habilidad que otorga).
- Comprar → el curso avanza con el tiempo (§6).
- Al completar → habilidad añadida al CV → mejores ofertas.

### 4.5 Emprendimiento
- Requisitos: dinero + habilidades mínimas.
- Montar negocio → inversión inicial → ingreso pasivo diario.
- El negocio aparece en el mapa.

### 4.6 Crédito
- Banco: préstamos (monto, interés, plazo en días).
- Pagos diarios automáticos contra la cuenta.
- Impago → penalización (reputación baja, interés acumulado).

### 4.7 Logros
Primer salario, primer curso completado, primer empleo, primer negocio, primer
préstamo, rachas (3/7 días), hitos de ahorro, construir edificios.

## 5. Catálogo curado de datos reales

- **Trabajos:** 20–30 roles reales con rangos salariales realistas y requisitos de
  habilidad (en datos, no código duro disperso).
- **Cursos:** 10–15 cursos reales con precio, duración y habilidad resultante.
- Ubicados en `lib/core/catalog.dart`.
- La interfaz de ofertas se diseña para que una API real (Remote OK, Adzuna) pueda
  sustituir al catálogo sin cambiar la arquitectura.

## 6. Tiempo (híbrido)

- **1 día real = 1 día en el juego.** Al abrir la app cada día:
  - se cobra el salario,
  - los cursos en curso avanzan,
  - llegan ofertas nuevas,
  - la racha de login crece.
- **Energía diaria** para acciones extra (acelerar curso, postular a más ofertas);
  se regenera al día siguiente.
- **Bonus de login diario** creciente (día 1–7).

## 7. Arquitectura de código

```
lib/
├── core/
│   ├── firebase_options.dart        (existe)
│   ├── models.dart                  → Character, CV, Financials, JobOffer, Course, Loan, Business
│   ├── catalog.dart                 → catálogo curado de trabajos y cursos
│   └── services/
│       ├── auth_service.dart        (existe; añade auto-save/load)
│       ├── savings_service.dart     (se adapta a economía simulada)
│       ├── job_service.dart         ofertas + postulación + salario
│       ├── education_service.dart   cursos + habilidades + CV
│       ├── business_service.dart    emprendimiento
│       ├── loan_service.dart        crédito
│       ├── time_service.dart        avance diario + energía + bonus login
│       └── achievement_service.dart logros
├── features/
│   ├── auth/welcome_screen.dart     (existe; apunta a GameScreenRPG)
│   └── game/
│       ├── game_screen_rpg.dart     (refactor: HUD + paneles)
│       ├── rpg_world_3d.dart        (ciudad + edificios interactivos)
│       └── widgets/                 paneles de cada sistema
└── main.dart                        (existe; registro de servicios)
```

Archivos a eliminar: `lib/features/game/game_screen_premium.dart`,
`lib/features/game/cyber_avatar.dart` (se reemplaza por widget de avatar dentro del
juego), `lib/services/` vacío. El test `widget_test.dart` se reescribe.

## 8. Persistencia

- **Auto-save:** listener sobre los cambios del modelo con debounce de 1 segundo →
  `saveProgress()` en Firestore.
- **Carga:** tras login anónimo, `loadProgress()` llena el modelo antes de mostrar el
  mundo.
- Documento de usuario: perfil, CV, finanzas, edificios, logros, progreso, fecha de
  último acceso (para el avance diario).

## 9. Orden de implementación (por dependencia)

1. **Fundación:** arreglar errores de compilación, unificar pantallas, modelo de
   datos completo, auto-save Firestore, economía simulada, registro de ingreso.
2. **Identidad + Trabajo:** creación de personaje, catálogo de ofertas, empleo,
   salario, avance diario.
3. **Educación + CV:** cursos, habilidades, mejores ofertas.
4. **Emprendimiento + Crédito:** negocios y préstamos.
5. **Mundo visual + pulido:** ciudad con distritos, logros, animaciones, tutorial,
   limpieza de avisos del analizador.

## 10. Criterios de éxito (v0.4.0)

- La app compila sin errores (`flutter analyze` limpio).
- El jugador puede: crear personaje, ver ofertas de trabajo, conseguir empleo,
  cobrar salario, comprar y completar un curso, ver su habilidad en el CV, recibir
  mejores ofertas, montar un negocio, pedir un préstamo.
- El progreso sobrevive a cerrar y reabrir la app (Firestore).
- El mundo isométrico refleja los edificios adquiridos.

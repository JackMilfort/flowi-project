import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/models.dart';

class RpgWorld3D extends StatefulWidget {
  final UserProgress progress;
  final Function(int, String) onBuild;

  const RpgWorld3D({
    super.key,
    required this.progress,
    required this.onBuild,
  });

  @override
  State<RpgWorld3D> createState() => _RpgWorld3DState();
}

class _RpgWorld3DState extends State<RpgWorld3D> with SingleTickerProviderStateMixin {
  double playerX = 0;
  double playerY = 0;
  bool isMoving = false;
  double walkCycle = 0;
  final List<Map<String, dynamic>> buildings = [];
  final List<Map<String, dynamic>> trees = [
    {'x': -3.0, 'y': -2.0},
    {'x': 4.0, 'y': -1.0},
    {'x': -2.0, 'y': 3.0},
    {'x': 5.0, 'y': 2.0},
  ];

  final Set<LogicalKeyboardKey> _pressedKeys = {};
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    HardwareKeyboard.instance.addHandler(_handleKeys);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeys);
    _animationController.dispose();
    super.dispose();
  }

  bool _handleKeys(KeyEvent event) {
    if (event is KeyDownEvent) {
      _pressedKeys.add(event.logicalKey);
      if (!_animationController.isAnimating) {
        _animationController.repeat();
      }
      setState(() => isMoving = true);
    } else if (event is KeyUpEvent) {
      _pressedKeys.remove(event.logicalKey);
      if (_pressedKeys.isEmpty) {
        _animationController.stop();
        setState(() => isMoving = false);
      }
    }
    _updatePosition();
    return true;
  }

  void _updatePosition() {
    double dx = 0;
    double dy = 0;
    const speed = 0.15;

    if (_pressedKeys.contains(LogicalKeyboardKey.keyW) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowUp)) {
      dy -= speed;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.keyS) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowDown)) {
      dy += speed;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.keyA) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowLeft)) {
      dx -= speed;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.keyD) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowRight)) {
      dx += speed;
    }

    setState(() {
      playerX += dx;
      playerY += dy;
      if (dx != 0 || dy != 0) {
        walkCycle += 0.3;
      }
    });
  }

  void _showBuildMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Color(0xFF1a1a2e),
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '🏗️ Construir',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _buildOption('Casa', 500, Colors.blue),
            _buildOption('Edificio', 1000, Colors.purple),
            _buildOption('Fábrica', 2000, Colors.orange),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildOption(String type, int cost, Color color) {
    final canAfford = widget.progress.totalSavings >= cost;
    return ListTile(
      leading: Icon(Icons.business, color: color),
      title: Text('$type (\$$cost)', style: const TextStyle(color: Colors.white)),
      subtitle: Text(
        canAfford ? 'Disponible' : 'Fondos insuficientes',
        style: TextStyle(color: canAfford ? Colors.green : Colors.red),
      ),
      enabled: canAfford,
      onTap: () {
        Navigator.pop(context);
        widget.onBuild(cost, type);
        setState(() {
          buildings.add({
            'x': playerX,
            'y': playerY,
            'type': type,
            'color': color,
          });
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          CustomPaint(
            size: Size.infinite,
            painter: IsometricWorldPainter(
              playerX: playerX,
              playerY: playerY,
              isMoving: isMoving,
              walkCycle: walkCycle,
              buildings: buildings,
              trees: trees,
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildStatCard(),
                  FloatingActionButton(
                    onPressed: _showBuildMenu,
                    backgroundColor: const Color(0xFF6C63FF),
                    child: const Icon(Icons.add_business, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 20,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildTouchControl(Icons.arrow_upward, LogicalKeyboardKey.arrowUp),
                const SizedBox(width: 8),
                _buildTouchControl(Icons.arrow_downward, LogicalKeyboardKey.arrowDown),
                const SizedBox(width: 8),
                _buildTouchControl(Icons.arrow_back, LogicalKeyboardKey.arrowLeft),
                const SizedBox(width: 8),
                _buildTouchControl(Icons.arrow_forward, LogicalKeyboardKey.arrowRight),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Nivel ${widget.progress.level}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          Text('💰 \$${widget.progress.totalSavings}',
              style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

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
}

class IsometricWorldPainter extends CustomPainter {
  final double playerX;
  final double playerY;
  final bool isMoving;
  final double walkCycle;
  final List<Map<String, dynamic>> buildings;
  final List<Map<String, dynamic>> trees;

  IsometricWorldPainter({
    required this.playerX,
    required this.playerY,
    required this.isMoving,
    required this.walkCycle,
    required this.buildings,
    required this.trees,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final centerY = size.height / 2 + 100;
    const tileSize = 30.0;

    // Cielo degradado
    final skyGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0xFF1a1a2e),
        const Color(0xFF16213e),
        const Color(0xFF0f3460),
      ],
    );
    final skyRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final skyPaint = Paint()..shader = skyGradient.createShader(skyRect);
    canvas.drawRect(skyRect, skyPaint);

    // Dibujar terreno (grid isométrico)
    for (var x = -10; x <= 10; x++) {
      for (var y = -10; y <= 10; y++) {
        final screenX = centerX + (x - playerX) * tileSize * 2;
        final screenY = centerY + (y - playerY) * tileSize;
        _drawTile(canvas, screenX, screenY, tileSize, x, y);
      }
    }

    // Dibujar árboles
    for (final tree in trees) {
      final treeX = centerX + ((tree['x'] as double) - playerX) * tileSize * 2;
      final treeY = centerY + ((tree['y'] as double) - playerY) * tileSize;
      _drawTree(canvas, treeX, treeY);
    }

    // Dibujar edificios
    for (final building in buildings) {
      final buildX = centerX + ((building['x'] as double) - playerX) * tileSize * 2;
      final buildY = centerY + ((building['y'] as double) - playerY) * tileSize;
      _drawBuilding(canvas, buildX, buildY, building['type'] as String, building['color'] as Color);
    }

    // Dibujar jugador
    final bounce = isMoving ? math.sin(walkCycle) * 5 : 0;
    _drawPlayer(canvas, centerX, centerY + bounce);
  }

  void _drawTile(Canvas canvas, double x, double y, double size, int gridX, int gridY) {
    final path = Path();
    path.moveTo(x, y - size);
    path.lineTo(x + size, y);
    path.lineTo(x, y + size);
    path.lineTo(x - size, y);
    path.close();

    final isGrass = (gridX + gridY).isEven;
    final tilePaint = Paint()
      ..color = (isGrass ? const Color(0xFF2d6a4f) : const Color(0xFF1b4332)).withOpacity(0.8)
      ..style = PaintingStyle.fill;
    
    final borderPaint = Paint()
      ..color = Colors.white.withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    canvas.drawPath(path, tilePaint);
    canvas.drawPath(path, borderPaint);
  }

  void _drawPlayer(Canvas canvas, double x, double y) {
    // Sombra
    final shadowPaint = Paint()..color = Colors.black.withOpacity(0.3);
    canvas.drawOval(Rect.fromCenter(center: Offset(x, y + 25), width: 30, height: 15), shadowPaint);

    // Cuerpo
    final bodyPaint = Paint()..color = const Color(0xFF6C63FF);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: 30, height: 40), const Radius.circular(8)),
      bodyPaint,
    );

    // Cabeza
    final headPaint = Paint()..color = const Color(0xFFFFCCBC);
    canvas.drawCircle(Offset(x, y - 25), 12, headPaint);

    // Ojos
    final eyePaint = Paint()..color = Colors.black;
    canvas.drawCircle(Offset(x - 4, y - 27), 2, eyePaint);
    canvas.drawCircle(Offset(x + 4, y - 27), 2, eyePaint);
  }

  void _drawTree(Canvas canvas, double x, double y) {
    // Tronco
    final trunkPaint = Paint()..color = const Color(0xFF8B4513);
    canvas.drawRect(Rect.fromCenter(center: Offset(x, y), width: 8, height: 20), trunkPaint);

    // Hojas (triángulo)
    final leavesPath = Path();
    leavesPath.moveTo(x, y - 35);
    leavesPath.lineTo(x + 20, y - 10);
    leavesPath.lineTo(x - 20, y - 10);
    leavesPath.close();

    final leavesPaint = Paint()..color = const Color(0xFF228B22);
    canvas.drawPath(leavesPath, leavesPaint);
  }

  void _drawBuilding(Canvas canvas, double x, double y, String type, Color color) {
    final height = type == 'Casa' ? 40.0 : (type == 'Edificio' ? 70.0 : 50.0);
    final width = type == 'Casa' ? 50.0 : (type == 'Edificio' ? 40.0 : 60.0);

    // Base del edificio
    final basePaint = Paint()..color = color.withOpacity(0.9);
    canvas.drawRect(Rect.fromCenter(center: Offset(x, y - height / 2), width: width, height: height), basePaint);

    // Techo
    final roofPath = Path();
    roofPath.moveTo(x - width / 2 - 5, y - height / 2);
    roofPath.lineTo(x, y - height / 2 - 20);
    roofPath.lineTo(x + width / 2 + 5, y - height / 2);
    roofPath.close();

    final roofPaint = Paint()..color = color.withOpacity(0.7);
    canvas.drawPath(roofPath, roofPaint);

    // Ventanas
    final windowPaint = Paint()..color = Colors.yellow.withOpacity(0.6);
    for (var i = 0; i < 3; i++) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(x - width / 4, y - height / 4 + i * 12),
          width: 8,
          height: 6,
        ),
        windowPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant IsometricWorldPainter oldDelegate) => true;
}

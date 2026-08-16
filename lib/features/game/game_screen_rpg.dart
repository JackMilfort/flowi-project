import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models.dart';
import 'rpg_world_3d.dart';

class GameScreenRPG extends StatelessWidget {
  const GameScreenRPG({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<UserProgress>();

    return Scaffold(
      body: Stack(
        children: [
          RpgWorld3D(
            progress: progress,
            onBuild: (x, y) {
              // Costo fijo de ejemplo para construir
              final cost = 500; 
              final type = "Casa";
              
              if (progress.totalSavings >= cost) {
                // Aquí iría la lógica real de construcción
                print("Construyendo $type en ($x,$y)");
                
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('🏗️ Construyendo $type en ($x,$y)'),
                    backgroundColor: Colors.green,
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('❌ Fondos insuficientes'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
          ),
          
          // UI Overlay
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Nivel ${progress.level}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '💰 Ahorrado: \$${progress.totalSavings}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    Text(
                      '🔥 Racha: ${progress.streakDays} días',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

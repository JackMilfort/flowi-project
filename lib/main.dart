import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'core/firebase_options.dart';
import 'core/models.dart';
import 'core/services/auth_service.dart';
import 'features/savings/savings_service.dart';
import 'features/game/game_screen_rpg.dart'; // Import explícito
import 'features/auth/welcome_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const FlowiApp());
}

class FlowiApp extends StatelessWidget {
  const FlowiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (context) => UserProgress()),
        Provider(create: (context) => SavingsService(context.read<UserProgress>())),
      ],
      child: MaterialApp(
        title: 'Flowi RPG',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF00F0FF),
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
        ),
        home: const AuthWrapper(),
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();

    if (authService.isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
        ),
      );
    }

    // CAMBIA AQUÍ: Usa GameScreenRPG en lugar de GameScreenPremium
    return authService.isAuthenticated 
        ? GameScreenRPG() 
        : const WelcomeScreen();
  }
}

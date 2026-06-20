import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/mobile_theme_provider.dart';
import 'providers/wallet_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/home_shell.dart';
import 'services/onboarding_storage.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const UpeuFidelidadApp());
}

class UpeuFidelidadApp extends StatelessWidget {
  const UpeuFidelidadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => MobileThemeProvider()..cargarDesdeAdmin()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..inicializar()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
      ],
      child: Consumer<MobileThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            title: 'UPeU Fidelidad',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(config: themeProvider.config),
            home: const _AppGate(),
          );
        },
      ),
    );
  }
}

/// Decide qué se muestra primero: onboarding (solo la primera vez) y
/// luego el flujo normal de autenticación.
class _AppGate extends StatefulWidget {
  const _AppGate();

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  bool? _mostrarOnboarding;

  @override
  void initState() {
    super.initState();
    _resolverOnboarding();
  }

  Future<void> _resolverOnboarding() async {
    final visto = await OnboardingStorage.yaVisto();
    if (!mounted) return;
    setState(() => _mostrarOnboarding = !visto);
  }

  @override
  Widget build(BuildContext context) {
    if (_mostrarOnboarding == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_mostrarOnboarding == true) {
      return OnboardingScreen(
        onFinish: () => setState(() => _mostrarOnboarding = false),
      );
    }

    return const _AuthGate();
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    switch (auth.estado) {
      case EstadoAuth.cargando:
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      case EstadoAuth.autenticado:
        return const HomeShell();
      case EstadoAuth.noAutenticado:
        return const LoginScreen();
    }
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/mobile_theme_provider.dart';
import '../../theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _enviando = false;
  bool _verPassword = false;

  Future<void> _manejarLogin() async {
    setState(() => _enviando = true);
    final auth = context.read<AuthProvider>();
    await auth.login(_usernameCtrl.text.trim(), _passwordCtrl.text);
    if (mounted) setState(() => _enviando = false);
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final mobileTheme = context.watch<MobileThemeProvider>().config;
    final ink = AppColors.ink;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 18),
                      // Marca + título en bloque neo-brutal.
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: mobileTheme.primary,
                          borderRadius: NeoBrutal.rLg,
                          border: Border.all(color: ink, width: NeoBrutal.borderThick),
                          boxShadow: NeoBrutal.hardShadow(ink, dx: 5, dy: 5),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  height: 38,
                                  width: 38,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: ink, width: 2),
                                  ),
                                  child: Icon(Icons.smart_toy_outlined, color: mobileTheme.primary, size: 20),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'UNIVERSIDAD PERUANA UNIÓN',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      letterSpacing: 1.1,
                                      color: Colors.white70,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Fidelidad\ncon propósito.',
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                height: 1.1,
                                letterSpacing: -.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Acumula puntos, canjea beneficios y participa del ecosistema UPeU.',
                              style: TextStyle(color: Colors.white70, fontSize: 13.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),

                      TextField(
                        controller: _usernameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Código UPeU o usuario',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: !_verPassword,
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_verPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                            onPressed: () => setState(() => _verPassword = !_verPassword),
                          ),
                        ),
                        onSubmitted: (_) => _enviando ? null : _manejarLogin(),
                      ),

                      if (auth.errorLogin != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.terracota100,
                            borderRadius: NeoBrutal.rSm,
                            border: Border.all(color: ink.withOpacity(.2), width: NeoBrutal.borderThin),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, size: 18, color: AppColors.terracota500),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(auth.errorLogin!, style: const TextStyle(color: AppColors.terracota500, fontSize: 13, fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 22),
                      NeoButton(
                        label: _enviando ? 'Ingresando...' : 'Ingresar',
                        icon: Icons.login_rounded,
                        background: mobileTheme.primary,
                        foreground: Colors.white,
                        borderColor: ink,
                        loading: _enviando,
                        onPressed: _enviando ? null : _manejarLogin,
                      ),

                      const Spacer(),
                      const SizedBox(height: 16),
                      Center(
                        child: TextButton.icon(
                          onPressed: () => context.read<MobileThemeProvider>().cargarDesdeAdmin(),
                          icon: const Icon(Icons.palette_outlined, size: 16),
                          label: Text('Tema: ${mobileTheme.nombre}', style: const TextStyle(fontSize: 12.5)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

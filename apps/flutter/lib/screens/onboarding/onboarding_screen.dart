import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/onboarding_storage.dart';
import '../../theme/app_theme.dart';

/// Onboarding de bienvenida — se muestra una sola vez antes del login.
/// Estética neo-brutal + bento, con el robot mascota como guía.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinish;
  const OnboardingScreen({super.key, required this.onFinish});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingPage {
  final String title;
  final String body;
  final IconData icon;
  final Color color;
  final Widget Function(Color ink) illustration;

  const _OnboardingPage({
    required this.title,
    required this.body,
    required this.icon,
    required this.color,
    required this.illustration,
  });
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  late final List<_OnboardingPage> _pages = [
    _OnboardingPage(
      title: 'Acumula puntos\nen lo que ya haces',
      body: 'Cada actividad académica, check-in y misión completada suma puntos a tu billetera UPeU.',
      icon: Icons.bolt_rounded,
      color: AppColors.verde600,
      illustration: (ink) => _BentoIllustration(
        ink: ink,
        color: AppColors.verde600,
        icon: Icons.account_balance_wallet_rounded,
      ),
    ),
    _OnboardingPage(
      title: 'Canjea beneficios\nreales',
      body: 'Descuentos, productos y recompensas institucionales — busca, filtra y canjea en segundos.',
      icon: Icons.storefront_rounded,
      color: AppColors.oro500,
      illustration: (ink) => _BentoIllustration(
        ink: ink,
        color: AppColors.oro500,
        icon: Icons.card_giftcard_rounded,
      ),
    ),
    _OnboardingPage(
      title: 'Tu robot valida\ntodo por ti',
      body: 'Un QR claro y seguro confirma cada canje al instante, con o sin conexión.',
      icon: Icons.smart_toy_rounded,
      color: AppColors.terracota500,
      illustration: (ink) => _RobotGreeting(ink: ink, color: AppColors.terracota500),
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _terminar() async {
    await OnboardingStorage.marcarVisto();
    HapticFeedback.mediumImpact();
    widget.onFinish();
  }

  void _siguiente() {
    if (_page == _pages.length - 1) {
      _terminar();
      return;
    }
    HapticFeedback.selectionClick();
    _controller.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink;
    final current = _pages[_page];

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F1),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: List.generate(_pages.length, (i) {
                        final active = i == _page;
                        return Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            margin: const EdgeInsets.only(right: 6),
                            height: 6,
                            decoration: BoxDecoration(
                              color: active ? ink : ink.withOpacity(.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  TextButton(
                    onPressed: _terminar,
                    child: Text('Omitir', style: TextStyle(color: ink.withOpacity(.55), fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) {
                  HapticFeedback.selectionClick();
                  setState(() => _page = i);
                },
                itemBuilder: (context, i) {
                  final p = _pages[i];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(28, 16, 28, 0),
                    child: Column(
                      children: [
                        const Spacer(),
                        SizedBox(height: 220, child: p.illustration(ink)),
                        const Spacer(),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: p.color,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: ink, width: 1.6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(p.icon, size: 13, color: Colors.white),
                                const SizedBox(width: 5),
                                Text('Paso ${i + 1} de ${_pages.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            p.title,
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.12, letterSpacing: -.4),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            p.body,
                            style: TextStyle(fontSize: 14, color: ink.withOpacity(.62), height: 1.4),
                          ),
                        ),
                        const SizedBox(height: 28),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: NeoButton(
                label: _page == _pages.length - 1 ? 'Comenzar' : 'Siguiente',
                icon: _page == _pages.length - 1 ? Icons.rocket_launch_rounded : Icons.arrow_forward_rounded,
                background: current.color,
                foreground: Colors.white,
                borderColor: ink,
                onPressed: _siguiente,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ilustración bento genérica: un bloque grande con icono central y
/// dos bloques pequeños decorativos alrededor, simulando el patrón
/// bento grid usado en el resto de la app.
class _BentoIllustration extends StatelessWidget {
  final Color ink;
  final Color color;
  final IconData icon;
  const _BentoIllustration({required this.ink, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(left: 8, top: 18, child: _miniBlock(AppColors.oro500, Icons.star_rounded, 56)),
        Positioned(right: 4, bottom: 30, child: _miniBlock(AppColors.verde600, Icons.check_rounded, 50)),
        Container(
          height: 170,
          width: 170,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(34),
            border: Border.all(color: ink, width: NeoBrutal.borderThick),
            boxShadow: NeoBrutal.hardShadow(ink, dx: 6, dy: 6),
          ),
          child: Icon(icon, color: Colors.white, size: 72),
        ),
      ],
    );
  }

  Widget _miniBlock(Color c, IconData i, double size) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ink, width: 2),
        boxShadow: [BoxShadow(color: ink, offset: const Offset(3, 3), blurRadius: 0)],
      ),
      child: Icon(i, color: Colors.white, size: size * .42),
    );
  }
}

/// Saludo del robot mascota para el último slide de onboarding.
class _RobotGreeting extends StatefulWidget {
  final Color ink;
  final Color color;
  const _RobotGreeting({required this.ink, required this.color});

  @override
  State<_RobotGreeting> createState() => _RobotGreetingState();
}

class _RobotGreetingState extends State<_RobotGreeting> with SingleTickerProviderStateMixin {
  late final AnimationController _bob;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _bob,
      builder: (context, _) {
        final dy = (_bob.value - .5) * -10;
        return Transform.translate(
          offset: Offset(0, dy),
          child: Container(
            height: 130,
            width: 130,
            decoration: BoxDecoration(
              color: widget.color,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: widget.ink, width: NeoBrutal.borderThick),
              boxShadow: NeoBrutal.hardShadow(widget.ink, dx: 5, dy: 5),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: 18,
                  child: Container(
                    height: 44,
                    width: 70,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1720),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [_eye(), const SizedBox(width: 10), _eye()],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 30,
                  child: Container(
                    height: 5,
                    width: 22,
                    decoration: BoxDecoration(color: Colors.white.withOpacity(.9), borderRadius: BorderRadius.circular(20)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _eye() {
    return Container(
      height: 13,
      width: 13,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(7)),
    );
  }
}

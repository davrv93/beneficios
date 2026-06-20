import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../theme/app_theme.dart';

/// Diálogo de canje confirmado, con mascota robot y QR responsive.
///
/// Reemplaza al antiguo "UbvfMascotProtocolDialog": la mascota animal
/// (orejas + cara difusa) se cambia por un robot geométrico simple y
/// amigable, coherente con la estética neo-brutal de la app.
/// El QR ahora se ajusta con LayoutBuilder a su contenedor disponible,
/// así no se deforma ni genera overflow en pantallas angostas.
class RedemptionRobotDialog extends StatefulWidget {
  final String codigo;
  final String? qrPayload;

  const RedemptionRobotDialog({
    super.key,
    required this.codigo,
    this.qrPayload,
  });

  @override
  State<RedemptionRobotDialog> createState() => _RedemptionRobotDialogState();
}

class _RedemptionRobotDialogState extends State<RedemptionRobotDialog>
    with TickerProviderStateMixin {
  late final AnimationController _bob;
  late final AnimationController _blink;
  int _step = 0;

  final _steps = const [
    'Verificando puntos',
    'Generando código seguro',
    'Creando tu QR',
    'Listo para canjear',
  ];

  @override
  void initState() {
    super.initState();

    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _runSteps();
  }

  Future<void> _runSteps() async {
    for (var i = 0; i < _steps.length; i++) {
      if (!mounted) return;
      if (i > 0) HapticFeedback.selectionClick();
      setState(() => _step = i);
      await Future.delayed(const Duration(milliseconds: 480));
    }
    if (mounted) HapticFeedback.mediumImpact();
  }

  @override
  void dispose() {
    _bob.dispose();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = AppColors.ink;

    return Dialog(
      insetPadding: const EdgeInsets.all(18),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: NeoBrutal.rLg,
            border: Border.all(color: ink, width: NeoBrutal.borderThick),
            boxShadow: NeoBrutal.hardShadow(ink, dx: 6, dy: 6),
          ),
          // SingleChildScrollView evita overflow vertical en pantallas
          // bajas (landscape, teclado abierto, dispositivos pequeños).
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _bob,
                builder: (context, _) {
                  final dy = math.sin(_bob.value * math.pi) * -8;
                  return Transform.translate(
                    offset: Offset(0, dy),
                    child: _RobotMascot(
                      primary: c.primary,
                      accent: c.tertiary,
                      ink: ink,
                      blink: _blink,
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                '¡Canje listo!',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: c.onSurface,
                  letterSpacing: -.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tu robot de confianza preparó todo',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.onSurface.withOpacity(.6), fontSize: 13.5),
              ),
              const SizedBox(height: 18),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.primary.withOpacity(.07),
                  borderRadius: NeoBrutal.rMd,
                  border: Border.all(color: ink.withOpacity(.18), width: NeoBrutal.borderThin),
                ),
                child: Column(
                  children: List.generate(_steps.length, (index) {
                    final done = index <= _step;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            height: 22,
                            width: 22,
                            decoration: BoxDecoration(
                              color: done ? c.primary : Colors.transparent,
                              shape: BoxShape.circle,
                              border: Border.all(color: done ? c.primary : ink.withOpacity(.3), width: 1.6),
                            ),
                            child: done
                                ? const Icon(Icons.check, size: 14, color: Colors.white)
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _steps[index],
                              style: TextStyle(
                                fontWeight: done ? FontWeight.w800 : FontWeight.w500,
                                fontSize: 13.5,
                                color: done ? c.onSurface : c.onSurface.withOpacity(.45),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),

              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.secondary.withOpacity(.14),
                  borderRadius: NeoBrutal.rSm,
                  border: Border.all(color: ink.withOpacity(.18), width: NeoBrutal.borderThin),
                ),
                child: Column(
                  children: [
                    Text(
                      widget.codigo,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Código de canje',
                      style: TextStyle(fontSize: 11.5, color: c.onSurface.withOpacity(.55)),
                    ),
                  ],
                ),
              ),

              if (widget.qrPayload != null && widget.qrPayload!.isNotEmpty) ...[
                const SizedBox(height: 16),
                ResponsiveQr(data: widget.qrPayload!, maxSize: 190),
                const SizedBox(height: 8),
                Text(
                  'Disponible sin conexión después del canje',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: c.onSurface.withOpacity(.55)),
                ),
              ],

              const SizedBox(height: 18),
              NeoButton(
                label: 'Entendido',
                icon: Icons.check_circle_outline,
                background: c.primary,
                foreground: Colors.white,
                borderColor: ink,
                onPressed: () => Navigator.pop(context),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ─────────────────────────────────────────────────────────────────────────
/// QR RESPONSIVE — corrige el bug de deformación / overflow / líneas
/// amarillas: ya no se le da un `size` fijo en píxeles sin relación al
/// ancho real disponible. Aquí se mide el ancho del padre con
/// LayoutBuilder y se calcula un tamaño cuadrado que SIEMPRE cabe, con un
/// tope máximo (maxSize) y un mínimo legible.
/// ─────────────────────────────────────────────────────────────────────────
class ResponsiveQr extends StatelessWidget {
  final String data;
  final double maxSize;
  final EdgeInsetsGeometry padding;

  const ResponsiveQr({
    super.key,
    required this.data,
    this.maxSize = 220,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Ancho disponible real (puede venir acotado por un BottomSheet,
        // un Dialog angosto, o un teléfono de 320px de ancho).
        final available = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width - 48;

        final innerMax = (available - padding.horizontal).clamp(96.0, maxSize);
        final qrSize = math.min(innerMax, maxSize);

        return Center(
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: NeoBrutal.rMd,
              border: Border.all(color: AppColors.ink, width: NeoBrutal.borderThick),
            ),
            // QrImageView ya es cuadrado y respeta `size` exactamente, así
            // que basta con que `size` nunca exceda el espacio real.
            child: QrImageView(
              data: data,
              size: qrSize,
              // gapless evita "costuras" de aliasing en los módulos del QR
              // al renderizar en tamaños no enteros (causa visual de las
              // líneas/artefactos de color reportadas).
              gapless: true,
              backgroundColor: Colors.white,
              errorStateBuilder: (context, error) => SizedBox(
                width: qrSize,
                height: qrSize,
                child: Center(
                  child: Text(
                    'No se pudo generar el QR',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.terracota500, fontSize: 12),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// ─────────────────────────────────────────────────────────────────────────
/// ROBOT MASCOTA — geometría simple (cuadrados/círculos redondeados),
/// antenas, ojos que parpadean, sonrisa fija. Construido 100% con
/// shapes de Flutter (sin assets externos) para que sea liviano y se
/// adapte a cualquier paleta de color del tema activo.
/// ─────────────────────────────────────────────────────────────────────────
class _RobotMascot extends StatelessWidget {
  final Color primary;
  final Color accent;
  final Color ink;
  final Animation<double> blink;

  const _RobotMascot({
    required this.primary,
    required this.accent,
    required this.ink,
    required this.blink,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 132,
      width: 132,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Antenas
          Positioned(top: 0, left: 38, child: _antenna(accent)),
          Positioned(top: 0, right: 38, child: _antenna(primary)),

          // Cabeza
          Positioned(
            top: 14,
            child: Container(
              height: 100,
              width: 108,
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: ink, width: 3),
                boxShadow: [
                  BoxShadow(color: ink, offset: const Offset(3, 3), blurRadius: 0),
                ],
              ),
            ),
          ),

          // Visor (pantalla facial)
          Positioned(
            top: 30,
            child: Container(
              height: 56,
              width: 84,
              decoration: BoxDecoration(
                color: const Color(0xFF0F1720),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: ink, width: 2),
              ),
              child: AnimatedBuilder(
                animation: blink,
                builder: (context, _) {
                  // Parpadeo: durante una ventana corta del ciclo, los ojos
                  // se "cierran" brevemente.
                  final t = blink.value;
                  final closed = t > 0.94 && t < 0.98;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _eye(accent, closed),
                      const SizedBox(width: 14),
                      _eye(accent, closed),
                    ],
                  );
                },
              ),
            ),
          ),

          // Sonrisa
          Positioned(
            top: 92,
            child: Container(
              height: 6,
              width: 26,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.9),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),

          // Orejas/auriculares laterales
          Positioned(left: 4, top: 52, child: _earKnob(accent)),
          Positioned(right: 4, top: 52, child: _earKnob(primary)),

          // Chispa decorativa
          Positioned(top: 6, right: 14, child: Icon(Icons.auto_awesome, size: 16, color: accent)),
        ],
      ),
    );
  }

  Widget _antenna(Color color) {
    return Column(
      children: [
        Container(
          height: 8,
          width: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: ink, width: 2),
          ),
        ),
        Container(height: 14, width: 3, color: ink),
      ],
    );
  }

  Widget _eye(Color color, bool closed) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      height: closed ? 2.5 : 16,
      width: 16,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }

  Widget _earKnob(Color color) {
    return Container(
      height: 22,
      width: 10,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: ink, width: 2),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// ─────────────────────────────────────────────────────────────────────────
/// PALETA INSTITUCIONAL UPeU — base para el modo "fallback" y para derivar
/// variantes. Se mantiene cálida/institucional pero se usa con bloques
/// duros (neo-brutalismo) en vez de degradados suaves.
/// ─────────────────────────────────────────────────────────────────────────
class AppColors {
  static const tierra900 = Color(0xFF2B1B12);
  static const tierra700 = Color(0xFF5C4030);
  static const tierra400 = Color(0xFF8A7361);
  static const crema100 = Color(0xFFFBF6EE);
  static const crema200 = Color(0xFFF2E9D8);
  static const crema300 = Color(0xFFE8DCC3);
  static const verde600 = Color(0xFF3F6B3E);
  static const verde700 = Color(0xFF2F5230);
  static const verde100 = Color(0xFFE4EEE0);
  static const oro500 = Color(0xFFC79A3D);
  static const oro100 = Color(0xFFF6ECD3);
  static const terracota500 = Color(0xFFB85C38);
  static const terracota100 = Color(0xFFF5E2D8);

  // Tinta "dura" para bordes/sombras neo-brutales (no negro puro: queda
  // más cálida y on-brand que el #000 típico de neo-brutalismo genérico).
  static const ink = Color(0xFF181311);
}

/// ─────────────────────────────────────────────────────────────────────────
/// POLIMORFISMO DE TEMA
/// La app recibe configuración remota (colores, modo claro/oscuro, nombre)
/// desde el panel admin de UPeU y el mismo árbol de widgets se repinta
/// con identidades visuales distintas sin tocar una sola pantalla.
/// Aquí además derivamos tokens "duros" (bordes/sombras) a partir de los
/// colores remotos, para que el neo-brutalismo se adapte a cualquier
/// paleta que el admin configure.
/// ─────────────────────────────────────────────────────────────────────────
class MobileThemeConfig {
  final String nombre;
  final String modo;
  final Color brand;
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color background;
  final Color surface;
  final Color textMain;
  final Color textMuted;

  const MobileThemeConfig({
    required this.nombre,
    required this.modo,
    required this.brand,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.background,
    required this.surface,
    required this.textMain,
    required this.textMuted,
  });

  bool get isDark => modo == 'dark';

  /// Color de tinta para bordes/sombras neo-brutales: negro puro en modo
  /// oscuro (resalta sobre superficies oscuras con un halo), tinta cálida
  /// en modo claro.
  Color get ink => isDark ? Colors.black : AppColors.ink;

  factory MobileThemeConfig.fallback() {
    return const MobileThemeConfig(
      nombre: 'UPeU Institucional',
      modo: 'light',
      brand: Color(0xFF0C2340),
      primary: Color(0xFF1E3A8A),
      secondary: Color(0xFFC8A45D),
      accent: Color(0xFF10B981),
      background: Color(0xFFF8F6F1),
      surface: Color(0xFFFFFFFF),
      textMain: Color(0xFF1E1B16),
      textMuted: Color(0xFF6B6258),
    );
  }

  factory MobileThemeConfig.fromJson(Map<String, dynamic> json) {
    final src = (json['theme'] is Map<String, dynamic>)
        ? json['theme'] as Map<String, dynamic>
        : json;

    final fallback = MobileThemeConfig.fallback();

    return MobileThemeConfig(
      nombre: _asStr(src['nombre'] ?? src['name'], fallback.nombre),
      modo: _asStr(src['modo'] ?? src['mode'], fallback.modo),
      brand: _color(src['brand'] ?? src['upeu_brand'], fallback.brand),
      primary: _color(src['primary'], fallback.primary),
      secondary: _color(src['secondary'], fallback.secondary),
      accent: _color(src['accent'], fallback.accent),
      background: _color(src['background'] ?? src['app_bg'], fallback.background),
      surface: _color(src['surface'], fallback.surface),
      textMain: _color(src['text_main'] ?? src['textMain'], fallback.textMain),
      textMuted: _color(src['text_muted'] ?? src['textMuted'], fallback.textMuted),
    );
  }

  static String _asStr(dynamic value, String fallback) {
    if (value == null) return fallback;
    final v = value.toString().trim();
    return v.isEmpty ? fallback : v;
  }

  static Color _color(dynamic value, Color fallback) {
    if (value == null) return fallback;
    var v = value.toString().trim();
    if (v.isEmpty) return fallback;

    if (v.startsWith('#')) {
      v = v.substring(1);
    }

    if (v.length == 6) {
      v = 'FF$v';
    }

    try {
      return Color(int.parse(v, radix: 16));
    } catch (_) {
      return fallback;
    }
  }
}

/// ─────────────────────────────────────────────────────────────────────────
/// TOKENS NEO-BRUTALISTAS
/// Bordes gruesos, esquinas con poco radio, sombras "offset" sólidas
/// (sin blur) en vez de elevación Material estándar. Se exponen como
/// helpers para que cualquier pantalla los use de forma consistente.
/// ─────────────────────────────────────────────────────────────────────────
class NeoBrutal {
  static const radiusSm = 12.0;
  static const radiusMd = 18.0;
  static const radiusLg = 26.0;
  static const borderThin = 1.6;
  static const borderThick = 2.4;

  static BorderRadius rSm = BorderRadius.circular(radiusSm);
  static BorderRadius rMd = BorderRadius.circular(radiusMd);
  static BorderRadius rLg = BorderRadius.circular(radiusLg);

  static Border border(Color ink, {double width = borderThick}) =>
      Border.all(color: ink, width: width);

  /// Sombra dura sin blur, desplazada — la firma visual del neo-brutalismo.
  static List<BoxShadow> hardShadow(Color ink, {double dx = 4, double dy = 4}) {
    return [
      BoxShadow(color: ink, offset: Offset(dx, dy), blurRadius: 0, spreadRadius: 0),
    ];
  }

  static List<BoxShadow> softLift(Color color) => [
        BoxShadow(color: color.withOpacity(.18), blurRadius: 18, offset: const Offset(0, 8)),
      ];
}

/// Card neo-brutal reutilizable: fondo plano, borde duro, sombra offset
/// sólida. Pulsable con micro-animación "press" (la 4ta tendencia).
class NeoCard extends StatefulWidget {
  final Widget child;
  final Color background;
  final Color borderColor;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final BorderRadius? radius;
  final double shadowOffset;

  const NeoCard({
    super.key,
    required this.child,
    required this.background,
    required this.borderColor,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radius,
    this.shadowOffset = 4,
  });

  @override
  State<NeoCard> createState() => _NeoCardState();
}

class _NeoCardState extends State<NeoCard> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (widget.onTap == null) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.radius ?? NeoBrutal.rMd;
    final offset = _pressed ? widget.shadowOffset * 0.35 : widget.shadowOffset;

    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(
        _pressed ? widget.shadowOffset * 0.55 : 0,
        _pressed ? widget.shadowOffset * 0.55 : 0,
        0,
      ),
      decoration: BoxDecoration(
        color: widget.background,
        borderRadius: radius,
        border: Border.all(color: widget.borderColor, width: NeoBrutal.borderThick),
        boxShadow: [
          BoxShadow(
            color: widget.borderColor,
            offset: Offset(offset, offset),
            blurRadius: 0,
          ),
        ],
      ),
      padding: widget.padding,
      child: widget.child,
    );

    if (widget.onTap == null) return content;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapCancel: () => _setPressed(false),
      onTapUp: (_) => _setPressed(false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap!();
      },
      child: content,
    );
  }
}

/// Badge/chip neo-brutal de pequeño tamaño (estados, contadores, tags).
class NeoBadge extends StatelessWidget {
  final String text;
  final Color background;
  final Color borderColor;
  final Color textColor;
  final IconData? icon;

  const NeoBadge({
    super.key,
    required this.text,
    required this.background,
    required this.borderColor,
    required this.textColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: NeoBrutal.borderThin),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
              letterSpacing: .2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Botón neo-brutal "press-down": al tocar, el contenido se desplaza hacia
/// la sombra y la sombra desaparece, simulando que el botón se hunde.
/// Microinteracción táctil con feedback háptico — tendencia de apps de
/// beneficios/fintech jóvenes (Step, Cash App, Revolut Lite, etc).
class NeoButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final Color borderColor;
  final bool loading;
  final bool expand;

  const NeoButton({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.borderColor,
    this.icon,
    this.onPressed,
    this.loading = false,
    this.expand = true,
  });

  @override
  State<NeoButton> createState() => _NeoButtonState();
}

class _NeoButtonState extends State<NeoButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null || widget.loading;
    final offset = _pressed ? 0.0 : 4.0;

    final button = AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      transform: Matrix4.translationValues(_pressed ? 4 : 0, _pressed ? 4 : 0, 0),
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 18),
      width: widget.expand ? double.infinity : null,
      decoration: BoxDecoration(
        color: disabled ? widget.background.withOpacity(.5) : widget.background,
        borderRadius: NeoBrutal.rSm,
        border: Border.all(color: widget.borderColor, width: NeoBrutal.borderThick),
        boxShadow: [
          BoxShadow(color: widget.borderColor, offset: Offset(offset, offset), blurRadius: 0),
        ],
      ),
      child: Row(
        mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.loading) ...[
            SizedBox(
              height: 16,
              width: 16,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: widget.foreground),
            ),
            const SizedBox(width: 10),
          ] else if (widget.icon != null) ...[
            Icon(widget.icon, size: 19, color: widget.foreground),
            const SizedBox(width: 9),
          ],
          Flexible(
            child: Text(
              widget.label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: widget.foreground,
                fontWeight: FontWeight.w800,
                fontSize: 15,
                letterSpacing: .1,
              ),
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
      onTapCancel: disabled ? null : () => setState(() => _pressed = false),
      onTapUp: disabled ? null : (_) => setState(() => _pressed = false),
      onTap: disabled
          ? null
          : () {
              HapticFeedback.mediumImpact();
              widget.onPressed!();
            },
      child: button,
    );
  }
}

ThemeData buildAppTheme({MobileThemeConfig? config}) {
  final c = config ?? MobileThemeConfig.fallback();
  final ink = c.ink;

  final scheme = ColorScheme.fromSeed(
    seedColor: c.primary,
    primary: c.primary,
    secondary: c.secondary,
    tertiary: c.accent,
    surface: c.surface,
    brightness: c.isDark ? Brightness.dark : Brightness.light,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    fontFamily: 'Roboto',
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      foregroundColor: c.textMain,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w900,
        color: c.textMain,
        letterSpacing: -.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: NeoBrutal.rMd,
        side: BorderSide(color: ink, width: NeoBrutal.borderThick),
      ),
      margin: const EdgeInsets.symmetric(vertical: 8),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: NeoBrutal.rSm,
          side: BorderSide(color: ink, width: NeoBrutal.borderThick),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: NeoBrutal.rSm,
          side: BorderSide(color: ink, width: NeoBrutal.borderThick),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.textMain,
        side: BorderSide(color: ink, width: NeoBrutal.borderThick),
        shape: RoundedRectangleBorder(borderRadius: NeoBrutal.rSm),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      labelStyle: TextStyle(color: c.textMuted, fontSize: 12, fontWeight: FontWeight.w600),
      border: OutlineInputBorder(
        borderRadius: NeoBrutal.rSm,
        borderSide: BorderSide(color: ink, width: NeoBrutal.borderThin),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: NeoBrutal.rSm,
        borderSide: BorderSide(color: ink, width: NeoBrutal.borderThin),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: NeoBrutal.rSm,
        borderSide: BorderSide(color: c.primary, width: NeoBrutal.borderThick),
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: c.surface,
      selectedItemColor: c.textMain,
      unselectedItemColor: c.textMuted,
      type: BottomNavigationBarType.fixed,
      selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
      unselectedLabelStyle: const TextStyle(fontSize: 11),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.textMain,
      contentTextStyle: TextStyle(color: c.background, fontWeight: FontWeight.w700),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: NeoBrutal.rSm,
        side: BorderSide(color: ink, width: NeoBrutal.borderThin),
      ),
    ),
  );
}

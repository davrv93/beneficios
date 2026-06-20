import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/mobile_theme_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_theme.dart';
import 'wallet/wallet_screen.dart';
import 'catalog/catalog_screen.dart';
import 'redemption/my_coupons_screen.dart';
import 'gamification/achievements_screen.dart';
import 'notifications/notifications_screen.dart';
import 'validation/qr_validation_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _NavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  const _NavItem(this.label, this.icon, this.activeIcon);
}

class _HomeShellState extends State<HomeShell> {
  int _indiceActual = 0;

  final _titulos = const [
    'Billetera',
    'Catálogo',
    'Mis cupones',
    'Logros',
    'Validar QR',
    'Avisos',
  ];

  final _navItems = const [
    _NavItem('Billetera', Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded),
    _NavItem('Catálogo', Icons.storefront_outlined, Icons.storefront_rounded),
    _NavItem('Cupones', Icons.confirmation_number_outlined, Icons.confirmation_number_rounded),
    _NavItem('Logros', Icons.emoji_events_outlined, Icons.emoji_events_rounded),
    _NavItem('Validar', Icons.qr_code_scanner_rounded, Icons.qr_code_scanner_rounded),
    _NavItem('Avisos', Icons.notifications_outlined, Icons.notifications_rounded),
  ];

  Widget _pantallaActual() {
    switch (_indiceActual) {
      case 0:
        return const WalletScreen();
      case 1:
        return const CatalogScreen();
      case 2:
        return const MyCouponsScreen();
      case 3:
        return const AchievementsScreen();
      case 4:
        return const QrValidationScreen();
      case 5:
        return const NotificationsScreen();
      default:
        return const WalletScreen();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WalletProvider>().inicializar();
      context.read<MobileThemeProvider>().cargarDesdeAdmin();
    });
  }

  Future<void> _confirmarLogout() async {
    final ink = AppColors.ink;
    final c = Theme.of(context).colorScheme;

    final salir = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: NeoBrutal.rMd,
            border: Border.all(color: ink, width: NeoBrutal.borderThick),
            boxShadow: NeoBrutal.hardShadow(ink, dx: 5, dy: 5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Cerrar sesión', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              const SizedBox(height: 8),
              Text('Se cerrará la sesión en este dispositivo.', style: TextStyle(color: c.onSurface.withOpacity(.65), fontSize: 13.5)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: NeoButton(
                      label: 'Salir',
                      icon: Icons.logout,
                      background: AppColors.terracota500,
                      foreground: Colors.white,
                      borderColor: ink,
                      onPressed: () => Navigator.pop(dialogContext, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (salir == true && mounted) {
      context.read<WalletProvider>().detener();
      await context.read<AuthProvider>().logout();

      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = context.watch<MobileThemeProvider>().config;
    final c = Theme.of(context).colorScheme;
    final ink = AppColors.ink;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titulos[_indiceActual]),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Cuenta',
            shape: RoundedRectangleBorder(
              borderRadius: NeoBrutal.rSm,
              side: BorderSide(color: ink, width: NeoBrutal.borderThin),
            ),
            onSelected: (value) {
              if (value == 'logout') _confirmarLogout();
              if (value == 'theme') context.read<MobileThemeProvider>().cargarDesdeAdmin();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Text(
                  auth.usuario?.nombreCompleto ?? auth.usuario?.username ?? 'Usuario',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              PopupMenuItem(
                enabled: false,
                child: Text('Tema: ${theme.nombre}', style: const TextStyle(fontSize: 12)),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'theme',
                child: Row(children: [Icon(Icons.palette_outlined, size: 18), SizedBox(width: 8), Text('Recargar tema')]),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Row(children: [Icon(Icons.logout, size: 18), SizedBox(width: 8), Text('Cerrar sesión')]),
              ),
            ],
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: c.primary.withOpacity(.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ink.withOpacity(.18), width: 1.4),
              ),
              child: Icon(Icons.person_outline, size: 18, color: c.primary),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _pantallaActual(),
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: NeoBrutal.rLg,
            border: Border.all(color: ink, width: NeoBrutal.borderThick),
            boxShadow: NeoBrutal.hardShadow(ink, dx: 4, dy: 4),
          ),
          child: Row(
            children: List.generate(_navItems.length, (i) {
              final item = _navItems[i];
              final active = i == _indiceActual;
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _indiceActual = i);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: active ? c.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          active ? item.activeIcon : item.icon,
                          size: 21,
                          color: active ? Colors.white : c.onSurface.withOpacity(.55),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: active ? Colors.white : c.onSurface.withOpacity(.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

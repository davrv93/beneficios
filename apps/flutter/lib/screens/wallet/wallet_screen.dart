import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/wallet_provider.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../redemption/redeem_screen.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final _api = ApiClient().dio;
  List<dynamic> _transacciones = [];
  List<dynamic> _recompensas = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargarExtras());
  }

  Future<void> _cargarExtras() async {
    try {
      final tx = await _api.get('/wallet/transacciones', queryParameters: {'per_page': 10});
      final rw = await _api.get('/wallet/recompensas');
      if (!mounted) return;
      setState(() {
        _transacciones = tx.data['data'] ?? [];
        _recompensas = rw.data['items'] ?? [];
      });
    } catch (_) {}
  }

  Future<void> _refrescar(WalletProvider provider) async {
    await provider.refrescarManual();
    await _cargarExtras();
  }

  @override
  Widget build(BuildContext context) {
    final walletProvider = context.watch<WalletProvider>();
    final wallet = walletProvider.wallet;
    final c = Theme.of(context).colorScheme;
    final ink = AppColors.ink;

    return Scaffold(
      body: walletProvider.cargando
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _refrescar(walletProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  _SaldoHero(wallet: wallet, ink: ink),
                  if (wallet?['proximos_a_vencer'] != null && (wallet!['proximos_a_vencer'] as List).isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _AlertaVencimiento(lotes: wallet['proximos_a_vencer'], ink: ink),
                  ],

                  const SizedBox(height: 22),
                  _sectionTitle('Resumen', c),
                  const SizedBox(height: 10),
                  // BENTO GRID: bloques desiguales en una sola fila/grid,
                  // patrón típico de apps de beneficios para jóvenes.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: _bentoBlock(
                          icon: Icons.add_circle_outline,
                          label: 'Acumulados',
                          value: '${wallet?['puntos_acumulados_total'] ?? 0}',
                          color: AppColors.verde600,
                          ink: ink,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            _bentoBlock(
                              icon: Icons.redeem_outlined,
                              label: 'Canjeados',
                              value: '${wallet?['puntos_canjeados_total'] ?? 0}',
                              color: AppColors.oro500,
                              ink: ink,
                              compact: true,
                            ),
                            const SizedBox(height: 10),
                            _bentoBlock(
                              icon: Icons.hourglass_bottom_rounded,
                              label: 'Expirados',
                              value: '${wallet?['puntos_expirados_total'] ?? 0}',
                              color: AppColors.terracota500,
                              ink: ink,
                              compact: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),
                  _sectionTitle('Recompensas UPeU', c),
                  const SizedBox(height: 10),
                  if (_recompensas.isEmpty)
                    _emptyHint('Aún no hay recompensas universitarias disponibles.', c, ink)
                  else
                    ..._recompensas.take(5).map((r) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _RecompensaTile(recompensa: r, ink: ink),
                        )),

                  const SizedBox(height: 24),
                  _sectionTitle('Historial reciente', c),
                  const SizedBox(height: 10),
                  if (_transacciones.isEmpty)
                    _emptyHint('Aún no tienes movimientos.', c, ink)
                  else
                    ..._transacciones.map((t) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _MovimientoTile(tx: t, ink: ink),
                        )),
                ],
              ),
            ),
    );
  }

  Widget _sectionTitle(String text, ColorScheme c) {
    return Text(
      text,
      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: c.onSurface, letterSpacing: -.2),
    );
  }

  Widget _emptyHint(String text, ColorScheme c, Color ink) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: NeoBrutal.rSm,
        border: Border.all(color: ink.withOpacity(.18), width: NeoBrutal.borderThin),
      ),
      child: Text(text, style: TextStyle(color: c.onSurface.withOpacity(.55), fontSize: 13)),
    );
  }

  Widget _bentoBlock({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required Color ink,
    bool compact = false,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 12 : 18),
      decoration: BoxDecoration(
        color: color,
        borderRadius: NeoBrutal.rMd,
        border: Border.all(color: ink, width: NeoBrutal.borderThick),
        boxShadow: NeoBrutal.hardShadow(ink, dx: 3, dy: 3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: compact ? 18 : 24),
          SizedBox(height: compact ? 8 : 14),
          Text(
            value,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: compact ? 18 : 26,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(color: Colors.white.withOpacity(.85), fontSize: compact ? 10.5 : 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _SaldoHero extends StatelessWidget {
  final Map<String, dynamic>? wallet;
  final Color ink;
  const _SaldoHero({required this.wallet, required this.ink});

  @override
  Widget build(BuildContext context) {
    final saldo = wallet?['saldo_actual'] ?? 0;
    final mensaje = wallet?['arquitectura_puntos']?['mensaje'] ?? 'Los puntos vencen por ciclo académico.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.verde700,
        borderRadius: NeoBrutal.rLg,
        border: Border.all(color: ink, width: NeoBrutal.borderThick),
        boxShadow: NeoBrutal.hardShadow(ink, dx: 5, dy: 5),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -10,
            top: -10,
            child: Icon(Icons.savings_outlined, size: 90, color: Colors.white.withOpacity(.08)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('PUNTOS DISPONIBLES', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: .6)),
              const SizedBox(height: 8),
              Text('$saldo', style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900, height: 1)),
              const SizedBox(height: 8),
              Text(mensaje, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecompensaTile extends StatelessWidget {
  final dynamic recompensa;
  final Color ink;
  const _RecompensaTile({required this.recompensa, required this.ink});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return NeoCard(
      background: c.surface,
      borderColor: ink,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RedeemScreen(beneficioId: recompensa['id']))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(recompensa['nombre'] ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text(
                  recompensa['subtitulo'] ?? recompensa['descripcion'] ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: c.onSurface.withOpacity(.6)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          NeoBadge(
            text: '${recompensa['puntos_requeridos']} pts',
            background: AppColors.oro100,
            borderColor: ink.withOpacity(.2),
            textColor: AppColors.tierra700,
          ),
        ],
      ),
    );
  }
}

class _MovimientoTile extends StatelessWidget {
  final dynamic tx;
  final Color ink;
  const _MovimientoTile({required this.tx, required this.ink});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final puntos = tx['puntos'] ?? 0;
    final positivo = puntos >= 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: NeoBrutal.rSm,
        border: Border.all(color: ink.withOpacity(.16), width: NeoBrutal.borderThin),
      ),
      child: Row(
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: (positivo ? AppColors.verde600 : AppColors.terracota500).withOpacity(.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              positivo ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
              size: 17,
              color: positivo ? AppColors.verde600 : AppColors.terracota500,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tx['descripcion'] ?? tx['tipo'] ?? 'Movimiento', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                Text(
                  '${tx['created_at'] ?? ''} ${tx['ciclo_academico'] != null ? '· ciclo ${tx['ciclo_academico']}' : ''}',
                  style: TextStyle(fontSize: 11, color: c.onSurface.withOpacity(.5)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            '${positivo ? '+' : ''}$puntos',
            style: TextStyle(color: positivo ? AppColors.verde600 : AppColors.terracota500, fontWeight: FontWeight.w900, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _AlertaVencimiento extends StatelessWidget {
  final List lotes;
  final Color ink;
  const _AlertaVencimiento({required this.lotes, required this.ink});

  @override
  Widget build(BuildContext context) {
    final resumen = lotes.map((l) => '${l['puntos']} pts en ${l['dias_restantes']}d').join(' · ');
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.terracota100,
        borderRadius: NeoBrutal.rSm,
        border: Border.all(color: ink.withOpacity(.18), width: NeoBrutal.borderThin),
      ),
      child: Row(children: [
        const Icon(Icons.warning_amber_rounded, color: AppColors.terracota500, size: 19),
        const SizedBox(width: 8),
        Expanded(child: Text('Puntos por vencer: $resumen', style: const TextStyle(color: AppColors.terracota500, fontSize: 12.5, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

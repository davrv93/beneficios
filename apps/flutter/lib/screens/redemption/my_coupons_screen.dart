import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/redemption_robot_dialog.dart';

class MyCouponsScreen extends StatefulWidget {
  const MyCouponsScreen({super.key});

  @override
  State<MyCouponsScreen> createState() => _MyCouponsScreenState();
}

class _MyCouponsScreenState extends State<MyCouponsScreen> with SingleTickerProviderStateMixin {
  final _api = ApiClient().dio;
  late TabController _tabController;
  List<dynamic> _cupones = [];
  bool _cargando = true;

  final _estados = ['activos', 'usados', 'expirados'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) _cargar();
    });
    _cargar();
  }

  Future<void> _cargar() async {
    if (!mounted) return;
    setState(() => _cargando = true);

    try {
      final respuesta = await _api.get('/redemption/mis-cupones?estado=${_estados[_tabController.index]}');
      if (!mounted) return;
      setState(() {
        _cupones = respuesta.data['data'] ?? [];
        _cargando = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _cargando = false);

      if (e.response?.statusCode == 401) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sesión expirada. Cierra sesión e ingresa nuevamente.')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _cargando = false);
    }
  }

  void _mostrarQr(Map<String, dynamic> cupon) {
    final qrPayload = cupon['qr_payload'] as String?;
    if (qrPayload == null) return;

    final ink = AppColors.ink;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(
            top: BorderSide(color: ink, width: NeoBrutal.borderThick),
            left: BorderSide(color: ink, width: NeoBrutal.borderThick),
            right: BorderSide(color: ink, width: NeoBrutal.borderThick),
          ),
        ),
        // Padding horizontal moderado + SafeArea: evita que en pantallas
        // angostas (≤340px) el contenido del sheet se desborde.
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 14,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 4,
                  width: 40,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: ink.withOpacity(.2), borderRadius: BorderRadius.circular(4)),
                ),
                Text(
                  cupon['beneficio']['nombre'],
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  cupon['codigo_canje'],
                  style: const TextStyle(color: AppColors.tierra700, fontFamily: 'monospace', fontSize: 13),
                ),
                const SizedBox(height: 18),
                // ResponsiveQr mide el ancho real del sheet (constraints
                // de LayoutBuilder), por lo que nunca se deforma ni
                // desborda sin importar el ancho del dispositivo.
                ResponsiveQr(data: qrPayload, maxSize: 220),
                const SizedBox(height: 14),
                Text(
                  'Muestra este código al comercio para validar tu canje.\nDisponible sin conexión.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.tierra400, fontSize: 12),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = AppColors.ink;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis cupones'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: NeoBrutal.rSm,
              border: Border.all(color: ink, width: NeoBrutal.borderThin),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: c.primary,
                borderRadius: NeoBrutal.rSm,
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorPadding: const EdgeInsets.all(3),
              labelColor: Colors.white,
              unselectedLabelColor: c.onSurface.withOpacity(.6),
              labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
              dividerColor: Colors.transparent,
              tabs: const [Tab(text: 'Activos'), Tab(text: 'Usados'), Tab(text: 'Expirados')],
            ),
          ),
        ),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargar,
              child: _cupones.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(40),
                      children: [
                        Icon(Icons.confirmation_number_outlined, size: 52, color: c.onSurface.withOpacity(.25)),
                        const SizedBox(height: 12),
                        Text(
                          'No tienes cupones aquí todavía.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.onSurface.withOpacity(.5)),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(14),
                      itemCount: _cupones.length,
                      itemBuilder: (context, i) {
                        final cupon = _cupones[i];
                        final tieneQr = cupon['beneficio']['tipo'] == 'digital' && cupon['qr_payload'] != null;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: NeoCard(
                            background: c.surface,
                            borderColor: ink,
                            onTap: tieneQr ? () => _mostrarQr(cupon) : null,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        cupon['beneficio']['nombre'],
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${cupon['codigo_canje']} · ${cupon['puntos_utilizados']} pts',
                                        style: TextStyle(fontSize: 12.5, color: c.onSurface.withOpacity(.6)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (tieneQr)
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: c.tertiary.withOpacity(.14),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: ink.withOpacity(.2), width: 1.2),
                                    ),
                                    child: Icon(Icons.qr_code_2_rounded, color: c.tertiary, size: 22),
                                  )
                                else
                                  NeoBadge(
                                    text: cupon['estado'],
                                    background: AppColors.verde100,
                                    borderColor: ink.withOpacity(.2),
                                    textColor: AppColors.verde700,
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}

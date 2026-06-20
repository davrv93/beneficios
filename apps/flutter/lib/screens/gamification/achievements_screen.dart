import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  final _api = ApiClient().dio;
  Map<String, dynamic>? _progreso;
  List<dynamic> _misiones = [];
  List<dynamic> _acciones = [];
  String _mensaje = '';

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final nivel = await _api.get('/gamification/nivel');
      final misiones = await _api.get('/gamification/misiones');
      final acciones = await _api.get('/points/actions');
      if (!mounted) return;
      setState(() {
        _progreso = nivel.data;
        _misiones = misiones.data;
        _acciones = acciones.data['items'] ?? [];
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _mensaje = e.response?.statusCode == 401
            ? 'Sesión expirada. Cierra sesión e ingresa nuevamente.'
            : 'No se pudo cargar la información de puntos.';
        _progreso ??= {
          'nivel_actual': 'Sin datos',
          'es_nivel_maximo': true,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mensaje = 'No se pudo cargar la información de puntos.';
        _progreso ??= {
          'nivel_actual': 'Sin datos',
          'es_nivel_maximo': true,
        };
      });
    }
  }

  Future<void> _registrarAccion(String codigo) async {
    setState(() => _mensaje = 'Registrando acción...');
    try {
      final res = codigo == 'checkin_diario'
          ? await _api.post('/points/check-in')
          : await _api.post('/points/claim', data: {'codigo': codigo});
      setState(() => _mensaje = res.data['message'] ?? 'Acción registrada.');
      await _cargar();
    } catch (e) {
      setState(() => _mensaje = 'No se pudo registrar la acción.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = AppColors.ink;

    return Scaffold(
      body: _progreso == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargar,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (_mensaje.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.verde100,
                        borderRadius: NeoBrutal.rSm,
                        border: Border.all(color: ink.withOpacity(.18), width: NeoBrutal.borderThin),
                      ),
                      child: Text(_mensaje, style: const TextStyle(color: AppColors.verde700, fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                  _NivelCard(progreso: _progreso!, ink: ink),
                  const SizedBox(height: 24),
                  Text('Formas de ganar puntos', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: c.onSurface)),
                  const SizedBox(height: 10),

                  // BENTO: acciones en grid de 2 columnas, tarjetas cuadradas.
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _acciones.take(8).length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: .92,
                    ),
                    itemBuilder: (context, i) {
                      final a = _acciones[i];
                      return NeoCard(
                        background: c.surface,
                        borderColor: ink,
                        padding: const EdgeInsets.all(12),
                        onTap: () => _registrarAccion(a['codigo']),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: AppColors.oro100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.bolt_rounded, color: AppColors.oro500, size: 16),
                            ),
                            const Spacer(),
                            Text(
                              a['nombre'] ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '+${a['puntos_base']} pts',
                              style: const TextStyle(color: AppColors.oro500, fontWeight: FontWeight.w900, fontSize: 12.5),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 24),
                  Text('Misiones activas', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: c.onSurface)),
                  const SizedBox(height: 10),
                  if (_misiones.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: NeoBrutal.rSm,
                        border: Border.all(color: ink.withOpacity(.18), width: NeoBrutal.borderThin),
                      ),
                      child: Text('No tienes misiones activas por ahora.', style: TextStyle(color: c.onSurface.withOpacity(.55), fontSize: 13)),
                    )
                  else
                    ..._misiones.map((m) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MisionCard(mision: m, ink: ink),
                        )),
                ],
              ),
            ),
    );
  }
}

class _NivelCard extends StatelessWidget {
  final Map<String, dynamic> progreso;
  final Color ink;
  const _NivelCard({required this.progreso, required this.ink});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.oro500,
        borderRadius: NeoBrutal.rLg,
        border: Border.all(color: ink, width: NeoBrutal.borderThick),
        boxShadow: NeoBrutal.hardShadow(ink, dx: 5, dy: 5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(
          children: [
            const Icon(Icons.military_tech_rounded, color: Colors.white, size: 26),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                progreso['nivel_actual'] ?? '',
                style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Colors.white),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (progreso['es_nivel_maximo'] != true) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ((progreso['porcentaje_progreso'] ?? 0) / 100).clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: Colors.white38,
              valueColor: const AlwaysStoppedAnimation(Colors.white),
            ),
          ),
          const SizedBox(height: 8),
          Text('${progreso['puntos_para_siguiente']} puntos para ${progreso['siguiente_nivel']}', style: const TextStyle(color: Colors.white, fontSize: 13)),
        ] else
          const Text('Nivel máximo alcanzado', style: TextStyle(color: Colors.white)),
      ]),
    );
  }
}

class _MisionCard extends StatelessWidget {
  final dynamic mision;
  final Color ink;
  const _MisionCard({required this.mision, required this.ink});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return NeoCard(
      background: c.surface,
      borderColor: ink,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(mision['nombre'], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
        const SizedBox(height: 4),
        Text(mision['descripcion'] ?? '', style: TextStyle(fontSize: 12, color: c.onSurface.withOpacity(.6))),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ((mision['porcentaje'] ?? 0) / 100).clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: AppColors.crema300,
            valueColor: const AlwaysStoppedAnimation(AppColors.verde600),
          ),
        ),
        const SizedBox(height: 7),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('${mision['progreso_actual']}/${mision['meta_valor']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          Text('+${mision['puntos_recompensa']} pts', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.oro500)),
        ]),
      ]),
    );
  }
}

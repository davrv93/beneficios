import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../services/api_client.dart';
import '../../services/socket_service.dart';
import '../../theme/app_theme.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _api = ApiClient().dio;
  List<dynamic> _notificaciones = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
    _suscribirTiempoReal();
  }

  Future<void> _cargar() async {
    try {
      final respuesta = await _api.get('/notifications?per_page=20');
      if (!mounted) return;
      setState(() {
        _notificaciones = respuesta.data['data'] ?? [];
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

  void _suscribirTiempoReal() async {
    try {
      final socket = await SocketService().conectar();
      socket.off('notificacion:nueva');
      socket.on('notificacion:nueva', (_) => _cargar());
    } catch (_) {
      // Si no hay token o el socket falla, la pantalla sigue funcionando por HTTP.
    }
  }

  Future<void> _marcarLeida(int id) async {
    try {
      await _api.patch('/notifications/$id/leida');
      await _cargar();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = AppColors.ink;

    return Scaffold(
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargar,
              child: _notificaciones.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(40),
                      children: [
                        Icon(Icons.notifications_off_outlined, size: 52, color: c.onSurface.withOpacity(.25)),
                        const SizedBox(height: 12),
                        Text('No tienes notificaciones por ahora.', textAlign: TextAlign.center, style: TextStyle(color: c.onSurface.withOpacity(.5))),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _notificaciones.length,
                      itemBuilder: (context, i) {
                        final n = _notificaciones[i];
                        final leida = n['leida'] == true;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: NeoCard(
                            background: leida ? c.surface : c.tertiary.withOpacity(.08),
                            borderColor: ink,
                            onTap: () => _marcarLeida(n['id']),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (!leida)
                                  Container(
                                    margin: const EdgeInsets.only(top: 4, right: 10),
                                    height: 9,
                                    width: 9,
                                    decoration: const BoxDecoration(color: AppColors.oro500, shape: BoxShape.circle),
                                  ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(n['titulo'], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                      const SizedBox(height: 3),
                                      Text(n['cuerpo'], style: TextStyle(fontSize: 12.5, color: c.onSurface.withOpacity(.65))),
                                    ],
                                  ),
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

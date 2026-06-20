import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../redemption/redeem_screen.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _api = ApiClient().dio;
  List<dynamic> _beneficios = [];
  List<dynamic> _cercanos = [];
  bool _cargando = true;
  bool _usarUbicacion = false;
  String _busqueda = '';
  String _grupo = '';
  Position? _posicion;
  String _mensajeGeo = '';

  static const _grupos = [
    {'slug': '', 'label': 'Todo'},
    {'slug': 'alimentacion', 'label': 'Alimentación'},
    {'slug': 'salud', 'label': 'Salud'},
    {'slug': 'educacion', 'label': 'Educación'},
    {'slug': 'tecnologia', 'label': 'Tecnología'},
  ];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _activarUbicacion() async {
    final servicio = await Geolocator.isLocationServiceEnabled();
    if (!servicio) {
      setState(() => _mensajeGeo = 'Activa la ubicación del dispositivo para ver beneficios cercanos.');
      return;
    }

    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }

    if (permiso == LocationPermission.denied || permiso == LocationPermission.deniedForever) {
      setState(() => _mensajeGeo = 'No se autorizó ubicación. Mostramos catálogo general.');
      return;
    }

    final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    setState(() {
      _posicion = pos;
      _usarUbicacion = true;
      _mensajeGeo = 'Mostrando descuentos cercanos al campus o a tu ubicación.';
    });
    await _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    try {
      final params = <String, dynamic>{};
      if (_busqueda.isNotEmpty) params['q'] = _busqueda;
      if (_grupo.isNotEmpty) params['grupo'] = _grupo;
      if (_usarUbicacion && _posicion != null) {
        params['lat'] = _posicion!.latitude;
        params['lng'] = _posicion!.longitude;
        params['radio_km'] = 5;
      }
      final respuesta = await _api.get('/catalog/beneficios', queryParameters: params);
      _beneficios = respuesta.data['data'] ?? [];

      if (_posicion != null) {
        final inteligente = await _api.get('/catalog/inteligente', queryParameters: {
          'lat': _posicion!.latitude,
          'lng': _posicion!.longitude,
          'radio_km': 5,
        });
        _cercanos = inteligente.data['cercanos'] ?? [];
      }
    } catch (_) {
      _beneficios = [];
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = AppColors.ink;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(hintText: 'Buscar beneficios...', prefixIcon: Icon(Icons.search)),
                    onChanged: (v) => _busqueda = v,
                    onSubmitted: (_) => _cargar(),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: _usarUbicacion ? c.primary : c.surface,
                    borderRadius: NeoBrutal.rSm,
                    border: Border.all(color: ink, width: NeoBrutal.borderThin),
                  ),
                  child: IconButton(
                    tooltip: 'Usar ubicación',
                    onPressed: _activarUbicacion,
                    icon: Icon(_usarUbicacion ? Icons.near_me : Icons.near_me_outlined, color: _usarUbicacion ? Colors.white : c.onSurface),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemBuilder: (_, i) {
                final g = _grupos[i];
                final activo = _grupo == g['slug'];
                return GestureDetector(
                  onTap: () {
                    setState(() => _grupo = g['slug']!);
                    _cargar();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: activo ? c.primary : c.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: ink, width: activo ? NeoBrutal.borderThick : NeoBrutal.borderThin),
                    ),
                    child: Text(
                      g['label']!,
                      style: TextStyle(
                        color: activo ? Colors.white : c.onSurface,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                );
              },
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemCount: _grupos.length,
            ),
          ),
          if (_mensajeGeo.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Align(alignment: Alignment.centerLeft, child: Text(_mensajeGeo, style: const TextStyle(fontSize: 12, color: AppColors.tierra700))),
            ),
          if (_cercanos.isNotEmpty)
            SizedBox(
              height: 124,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                scrollDirection: Axis.horizontal,
                itemCount: _cercanos.take(6).length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final b = _cercanos[i];
                  return SizedBox(
                    width: 200,
                    child: NeoCard(
                      background: c.tertiary.withOpacity(.1),
                      borderColor: ink,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RedeemScreen(beneficioId: b['id']))),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.place_outlined, color: c.tertiary, size: 18),
                          const SizedBox(height: 8),
                          Text(b['nombre'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                          const SizedBox(height: 3),
                          Text(
                            '${b['marca']?['nombre'] ?? ''} · ${b['distancia_km'] ?? ''} km',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: c.onSurface.withOpacity(.6)),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          Expanded(
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : _beneficios.isEmpty
                    ? RefreshIndicator(
                        onRefresh: _cargar,
                        child: ListView(
                          padding: const EdgeInsets.all(40),
                          children: [
                            Icon(Icons.storefront_outlined, size: 52, color: c.onSurface.withOpacity(.25)),
                            const SizedBox(height: 12),
                            Text('No encontramos beneficios con ese filtro.', textAlign: TextAlign.center, style: TextStyle(color: c.onSurface.withOpacity(.5))),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _cargar,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          itemCount: _beneficios.length,
                          itemBuilder: (context, i) {
                            final b = _beneficios[i];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: NeoCard(
                                background: c.surface,
                                borderColor: ink,
                                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RedeemScreen(beneficioId: b['id']))),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(b['nombre'], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
                                              ),
                                              if (b['es_recompensa_universidad'] == true) ...[
                                                const SizedBox(width: 6),
                                                NeoBadge(text: 'UPeU', background: c.primary.withOpacity(.12), borderColor: ink.withOpacity(.2), textColor: c.primary),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            b['subtitulo'] ?? b['descripcion'] ?? '',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 12.5, color: c.onSurface.withOpacity(.62)),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    NeoBadge(
                                      text: '${b['puntos_requeridos']} pts',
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
          ),
        ],
      ),
    );
  }
}

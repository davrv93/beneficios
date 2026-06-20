import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/redemption_robot_dialog.dart';

/// Pantalla de validación de QR para operadores/staff.
///
/// Tiene DOS modos:
///  · Cámara en vivo (mobile_scanner) — modo principal.
///  · Entrada manual (pegar código) — respaldo, útil en simuladores
///    sin cámara, dispositivos sin permiso otorgado, o QR dañados.
///
/// `mobile_scanner` no depende de Firebase ni de Google ML Kit en modo
/// "fast" por defecto en Android, así que evita el problema típico de
/// builds rotos por inicialización de Firebase en iOS.
class QrValidationScreen extends StatefulWidget {
  const QrValidationScreen({super.key});

  @override
  State<QrValidationScreen> createState() => _QrValidationScreenState();
}

enum _Modo { camara, manual }

class _QrValidationScreenState extends State<QrValidationScreen> {
  final _api = ApiClient().dio;
  final _ctrl = TextEditingController();

  _Modo _modo = _Modo.camara;
  MobileScannerController? _scannerCtrl;
  bool _camaraLista = false;
  bool _huboErrorCamara = false;
  String _errorCamara = '';
  bool _pausadoTrasLectura = false;

  bool _procesando = false;
  String? _payload;
  Map<String, dynamic>? _preview;
  String? _mensaje;
  String? _error;

  @override
  void initState() {
    super.initState();
    _iniciarCamara();
  }

  void _iniciarCamara() {
    try {
      _scannerCtrl = MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.noDuplicates,
        facing: CameraFacing.back,
        torchEnabled: false,
      );
      _camaraLista = true;
    } catch (e) {
      // Si la cámara no puede inicializarse (permiso denegado, simulador
      // sin soporte, hardware no disponible), caemos automáticamente al
      // modo manual en vez de mostrar una pantalla rota.
      _huboErrorCamara = true;
      _errorCamara = 'No se pudo iniciar la cámara. Usa el modo manual.';
      _modo = _Modo.manual;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scannerCtrl?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_pausadoTrasLectura || _procesando) return;
    final codes = capture.barcodes;
    if (codes.isEmpty) return;

    final raw = codes.first.rawValue;
    if (raw == null || raw.trim().isEmpty) return;

    HapticFeedback.mediumImpact();
    setState(() => _pausadoTrasLectura = true);
    _ctrl.text = raw;
    _validar(desdeCamara: true);
  }

  void _cambiarModo(_Modo nuevo) {
    if (_modo == nuevo) return;
    setState(() {
      _modo = nuevo;
      _pausadoTrasLectura = false;
    });
  }

  Future<void> _validar({bool desdeCamara = false}) async {
    final value = _ctrl.text.trim();

    if (value.isEmpty) {
      setState(() {
        _error = 'Escanea o pega el código QR del alumno.';
        _mensaje = null;
      });
      return;
    }

    setState(() {
      _procesando = true;
      _payload = value;
      _preview = null;
      _mensaje = 'Validando código...';
      _error = null;
    });

    try {
      final res = await _api.post('/redemption/validar-qr/preview', data: {
        'qr_payload': value,
      });

      if (!mounted) return;

      setState(() {
        _preview = Map<String, dynamic>.from(res.data);
        _mensaje = res.data['message']?.toString() ?? 'Canje válido.';
        _error = null;
      });
    } on DioException catch (e) {
      if (!mounted) return;

      setState(() {
        _preview = null;
        _mensaje = null;
        _error = e.response?.data?['message']?.toString() ??
            (e.response?.statusCode == 401
                ? 'Sesión expirada. Cierra sesión e ingresa nuevamente.'
                : 'No se pudo validar el código.');
        if (desdeCamara) _pausadoTrasLectura = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _preview = null;
        _mensaje = null;
        _error = 'No se pudo validar el código.';
        if (desdeCamara) _pausadoTrasLectura = false;
      });
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _entregar() async {
    final payload = _payload;

    if (payload == null || payload.isEmpty) {
      setState(() => _error = 'Primero valida un código.');
      return;
    }

    setState(() {
      _procesando = true;
      _mensaje = 'Entregando premio...';
      _error = null;
    });

    try {
      final res = await _api.post('/redemption/validar-qr/consume', data: {
        'qr_payload': payload,
        'observacion': 'Entregado desde app móvil operador',
      });

      if (!mounted) return;

      final data = Map<String, dynamic>.from(res.data);
      final canje = Map<String, dynamic>.from(data['canje'] ?? {});
      final codigo = data['codigo']?.toString() ??
          canje['codigo']?.toString() ??
          _codigoCorto(payload);

      setState(() {
        _preview = data;
        _mensaje = data['message']?.toString() ?? 'Premio entregado correctamente.';
        _error = null;
      });

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => RedemptionRobotDialog(
          codigo: codigo,
          qrPayload: payload,
        ),
      );

      if (mounted) _limpiar();
    } on DioException catch (e) {
      if (!mounted) return;

      setState(() {
        _mensaje = null;
        _error = e.response?.data?['message']?.toString() ??
            (e.response?.statusCode == 409
                ? 'Este premio ya fue entregado anteriormente.'
                : 'No se pudo entregar el premio.');
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _mensaje = null;
        _error = 'No se pudo entregar el premio.';
      });
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  void _limpiar() {
    setState(() {
      _ctrl.clear();
      _payload = null;
      _preview = null;
      _mensaje = null;
      _error = null;
      _pausadoTrasLectura = false;
    });
  }

  String _codigoCorto(String value) {
    if (value.length <= 32) return value;
    return '${value.substring(0, 14)}...${value.substring(value.length - 10)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = AppColors.ink;
    final puedeEntregar = _preview?['puede_entregar'] == true;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Selector de modo (cámara / manual) — neo-brutal segmented.
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: NeoBrutal.rSm,
                border: Border.all(color: ink, width: NeoBrutal.borderThin),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _segButton(
                      label: 'Cámara',
                      icon: Icons.qr_code_scanner_rounded,
                      active: _modo == _Modo.camara,
                      color: c.primary,
                      onTap: () => _cambiarModo(_Modo.camara),
                    ),
                  ),
                  Expanded(
                    child: _segButton(
                      label: 'Manual',
                      icon: Icons.keyboard_alt_outlined,
                      active: _modo == _Modo.manual,
                      color: c.primary,
                      onTap: () => _cambiarModo(_Modo.manual),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (_modo == _Modo.camara) _buildCamaraCard(c, ink) else _buildManualCard(c, ink),

            const SizedBox(height: 14),
            TextField(
              controller: _ctrl,
              minLines: 1,
              maxLines: 3,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                labelText: 'Código detectado / pegado',
                hintText: 'UBV1..., UBVF... o código de canje',
              ),
            ),
            const SizedBox(height: 10),
            NeoButton(
              label: 'Validar código',
              icon: Icons.fact_check_outlined,
              background: c.primary,
              foreground: Colors.white,
              borderColor: ink,
              loading: _procesando && _mensaje == 'Validando código...',
              onPressed: _procesando ? null : () => _validar(),
            ),

            if (_mensaje != null) ...[
              const SizedBox(height: 14),
              _statusBox(Icons.verified_user_outlined, c.primary, _mensaje!, ink),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              _statusBox(Icons.error_outline, AppColors.terracota500, _error!, ink),
            ],
            if (_preview != null) ...[
              const SizedBox(height: 14),
              _infoCard(_preview!, c, ink),
            ],
            const SizedBox(height: 16),
            if (puedeEntregar)
              NeoButton(
                label: 'Entregar premio',
                icon: Icons.card_giftcard_rounded,
                background: c.tertiary,
                foreground: Colors.white,
                borderColor: ink,
                loading: _procesando && _mensaje == 'Entregando premio...',
                onPressed: _procesando ? null : _entregar,
              ),
            const SizedBox(height: 8),
            NeoButton(
              label: 'Nueva validación',
              icon: Icons.refresh,
              background: c.surface,
              foreground: c.onSurface,
              borderColor: ink,
              onPressed: _procesando ? null : _limpiar,
            ),
          ],
        ),
      ),
    );
  }

  Widget _segButton({
    required String label,
    required IconData icon,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: active ? Colors.white : color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : color,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCamaraCard(ColorScheme c, Color ink) {
    if (_huboErrorCamara || _scannerCtrl == null) {
      return NeoCard(
        background: c.surface,
        borderColor: ink,
        child: Column(
          children: [
            Icon(Icons.videocam_off_outlined, size: 40, color: AppColors.terracota500),
            const SizedBox(height: 10),
            Text(
              _errorCamara.isEmpty
                  ? 'La cámara no está disponible en este dispositivo.'
                  : _errorCamara,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.onSurface.withOpacity(.7), fontSize: 13),
            ),
            const SizedBox(height: 10),
            Text(
              'Usa el modo Manual para pegar el código.',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.onSurface.withOpacity(.5), fontSize: 12),
            ),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: NeoBrutal.rMd,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: NeoBrutal.rMd,
          border: Border.all(color: ink, width: NeoBrutal.borderThick),
          boxShadow: NeoBrutal.hardShadow(ink),
        ),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: _scannerCtrl,
                onDetect: _onDetect,
                // mobile_scanner 6.x exige 3 parámetros aquí:
                // (BuildContext, MobileScannerException, Widget? child).
                // El tercer parámetro es el widget por defecto que el
                // propio plugin renderizaría; no es necesario usarlo.
                errorBuilder: (context, error, child) => Container(
                  color: Colors.black87,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'No se pudo acceder a la cámara.\nRevisa los permisos en Ajustes.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ),
              // Marco visual de escaneo (puramente decorativo).
              IgnorePointer(
                child: Center(
                  child: Container(
                    width: 190,
                    height: 190,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: _pausadoTrasLectura ? Colors.greenAccent : Colors.white,
                        width: 3,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _pausadoTrasLectura ? 'Código detectado' : 'Apunta al QR del alumno',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: IconButton.filledTonal(
                  tooltip: 'Linterna',
                  onPressed: () => _scannerCtrl?.toggleTorch(),
                  icon: const Icon(Icons.flash_on_rounded, size: 18),
                  style: IconButton.styleFrom(backgroundColor: Colors.black45),
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildManualCard(ColorScheme c, Color ink) {
    return NeoCard(
      background: c.surface,
      borderColor: ink,
      child: Column(
        children: [
          Icon(Icons.content_paste_rounded, size: 40, color: c.primary),
          const SizedBox(height: 10),
          Text(
            'Modo manual',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: c.primary),
          ),
          const SizedBox(height: 6),
          Text(
            'Pega aquí el contenido del QR del alumno (útil sin cámara o en simuladores).',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.onSurface.withOpacity(.62), fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _statusBox(IconData icon, Color color, String text, Color ink) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(.09),
        borderRadius: NeoBrutal.rSm,
        border: Border.all(color: ink.withOpacity(.2), width: NeoBrutal.borderThin),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(Map<String, dynamic> data, ColorScheme c, Color ink) {
    final beneficio = Map<String, dynamic>.from(data['beneficio'] ?? {});
    final alumno = Map<String, dynamic>.from(data['alumno'] ?? {});
    final canje = Map<String, dynamic>.from(data['canje'] ?? {});

    final alumnoNombre = [
      alumno['nombres'],
      alumno['apellidos'],
    ].where((x) => x != null && x.toString().trim().isNotEmpty).join(' ');

    return NeoCard(
      background: c.surface,
      borderColor: ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PREMIO', style: TextStyle(color: c.primary, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1)),
          const SizedBox(height: 4),
          Text(
            beneficio['nombre']?.toString() ?? 'Beneficio no identificado',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          Divider(height: 24, color: ink.withOpacity(.15)),
          _row('Alumno', alumnoNombre.isEmpty ? alumno['username']?.toString() ?? 'No identificado' : alumnoNombre),
          _row('Código', canje['codigo']?.toString() ?? data['codigo']?.toString() ?? '-'),
          _row('Estado', data['estado']?.toString() ?? '-'),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 80, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}

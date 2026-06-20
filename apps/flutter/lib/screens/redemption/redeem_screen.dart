import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/redemption_robot_dialog.dart';

class RedeemScreen extends StatefulWidget {
  final int beneficioId;
  const RedeemScreen({super.key, required this.beneficioId});

  @override
  State<RedeemScreen> createState() => _RedeemScreenState();
}

class _RedeemScreenState extends State<RedeemScreen> {
  final _api = ApiClient().dio;
  Map<String, dynamic>? _beneficio;
  bool _requiere2fa = false;
  final _codigo2faCtrl = TextEditingController();
  String? _mensaje;
  bool _procesando = false;
  String? _codigoCanjeExitoso;
  String? _qrPayload;

  @override
  void initState() {
    super.initState();
    _cargarBeneficio();
  }

  @override
  void dispose() {
    _codigo2faCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarBeneficio() async {
    try {
      final respuesta = await _api.get('/catalog/beneficios/${widget.beneficioId}');
      if (!mounted) return;
      setState(() => _beneficio = Map<String, dynamic>.from(respuesta.data));
    } catch (_) {
      if (!mounted) return;
      setState(() => _mensaje = 'No se pudo cargar el beneficio.');
    }
  }

  Future<void> _confirmarCanje() async {
    setState(() {
      _procesando = true;
      _mensaje = null;
    });

    try {
      final respuesta = await _api.post('/redemption/canjear', data: {
        'beneficio_id': widget.beneficioId,
        if (_requiere2fa) 'confirmacion_2fa_codigo': _codigo2faCtrl.text,
      });

      final canje = Map<String, dynamic>.from(respuesta.data['canje'] ?? respuesta.data);
      final codigo = canje['codigo_canje']?.toString() ?? canje['codigo']?.toString() ?? 'CANJE-OK';
      final qr = canje['qr_payload']?.toString();

      if (!mounted) return;

      setState(() {
        _codigoCanjeExitoso = codigo;
        _qrPayload = qr;
      });

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => RedemptionRobotDialog(
          codigo: codigo,
          qrPayload: qr,
        ),
      );
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;

      if (statusCode == 428) {
        setState(() {
          _requiere2fa = true;
          _mensaje = 'Este canje requiere confirmación de seguridad.';
        });
      } else if (statusCode == 401) {
        setState(() => _mensaje = 'Sesión expirada. Cierra sesión e ingresa nuevamente.');
      } else {
        setState(() {
          _mensaje = e.response?.data?['message']?.toString() ?? 'No se pudo procesar el canje.';
        });
      }
    } catch (_) {
      setState(() => _mensaje = 'No se pudo procesar el canje.');
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _solicitarCodigo() async {
    try {
      await _api.post('/redemption/2fa/solicitar');
      setState(() => _mensaje = 'Código enviado. Revisa tus notificaciones.');
    } catch (_) {
      setState(() => _mensaje = 'No se pudo solicitar el código.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = AppColors.ink;

    if (_beneficio == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Canje')),
        body: Center(
          child: _mensaje == null
              ? const CircularProgressIndicator()
              : Text(_mensaje!, textAlign: TextAlign.center),
        ),
      );
    }

    if (_codigoCanjeExitoso != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Canje confirmado')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: NeoCard(
                background: c.surface,
                borderColor: ink,
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: 64,
                      width: 64,
                      decoration: BoxDecoration(
                        color: c.tertiary.withOpacity(.16),
                        shape: BoxShape.circle,
                        border: Border.all(color: ink, width: 2),
                      ),
                      child: Icon(Icons.verified_rounded, color: c.tertiary, size: 32),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Canje generado',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _codigoCanjeExitoso!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: c.primary,
                        letterSpacing: .6,
                      ),
                    ),
                    if (_qrPayload != null && _qrPayload!.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      ResponsiveQr(data: _qrPayload!, maxSize: 220),
                      const SizedBox(height: 10),
                      Text(
                        'Disponible sin conexión',
                        style: TextStyle(color: c.onSurface.withOpacity(.55), fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 18),
                    NeoButton(
                      label: 'Ver detalle del canje',
                      icon: Icons.smart_toy_outlined,
                      background: c.secondary,
                      foreground: Colors.white,
                      borderColor: ink,
                      onPressed: () {
                        showDialog<void>(
                          context: context,
                          builder: (_) => RedemptionRobotDialog(
                            codigo: _codigoCanjeExitoso!,
                            qrPayload: _qrPayload,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final b = _beneficio!;

    return Scaffold(
      appBar: AppBar(title: Text(b['nombre']?.toString() ?? 'Canje')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: NeoCard(
          background: c.surface,
          borderColor: ink,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                b['nombre']?.toString() ?? '',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                b['descripcion']?.toString() ?? '',
                style: TextStyle(color: c.onSurface.withOpacity(.7)),
              ),
              const SizedBox(height: 20),

              // Bento: dos bloques de resumen lado a lado.
              Row(
                children: [
                  Expanded(
                    child: _bentoStat(
                      label: 'Costo en puntos',
                      value: '${b['puntos_requeridos']} pts',
                      color: c.primary,
                      ink: ink,
                    ),
                  ),
                  if (b['modo_canje'] == 'mixto') ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: _bentoStat(
                        label: 'Complemento',
                        value: 'S/ ${b['precio_efectivo_complemento']}',
                        color: c.secondary,
                        ink: ink,
                      ),
                    ),
                  ],
                ],
              ),

              if (_requiere2fa) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.secondary.withOpacity(.12),
                    borderRadius: NeoBrutal.rSm,
                    border: Border.all(color: ink.withOpacity(.2), width: NeoBrutal.borderThin),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Este canje requiere confirmación de seguridad.', style: TextStyle(fontSize: 13.5)),
                      const SizedBox(height: 10),
                      NeoButton(
                        label: 'Solicitar código',
                        icon: Icons.sms_outlined,
                        background: c.surface,
                        foreground: c.onSurface,
                        borderColor: ink,
                        onPressed: _solicitarCodigo,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _codigo2faCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Código de 6 dígitos'),
                      ),
                    ],
                  ),
                ),
              ],

              if (_mensaje != null) ...[
                const SizedBox(height: 12),
                Text(_mensaje!, style: TextStyle(color: AppColors.terracota500, fontWeight: FontWeight.w600)),
              ],

              const SizedBox(height: 24),
              NeoButton(
                label: _procesando ? 'Procesando...' : 'Confirmar canje',
                icon: Icons.smart_toy_outlined,
                background: c.primary,
                foreground: Colors.white,
                borderColor: ink,
                loading: _procesando,
                onPressed: _procesando ? null : _confirmarCanje,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bentoStat({required String label, required String value, required Color color, required Color ink}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(.1),
        borderRadius: NeoBrutal.rSm,
        border: Border.all(color: ink.withOpacity(.18), width: NeoBrutal.borderThin),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

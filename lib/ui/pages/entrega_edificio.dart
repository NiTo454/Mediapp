import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:mediapp/components/my_app_bar.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/services/guardar_imagen.dart';
import 'package:mediapp/services/api_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mediapp/services/auth_service.dart';
import 'package:mediapp/services/qr_service.dart';
import 'package:mediapp/modelos/entrega_edificio_data.dart';
import 'package:mediapp/services/registro_local_service.dart';
import 'package:mediapp/modelos/form_status.dart';
import 'package:mediapp/ui/widgets/custom_scanner_overlay.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class QREntregaEdificio extends StatefulWidget {
  const QREntregaEdificio({super.key});

  @override
  State<QREntregaEdificio> createState() => _QREntregaEdificioState();
}

class _QREntregaEdificioState extends State<QREntregaEdificio> with SingleTickerProviderStateMixin {
  final ValueNotifier<List<String>> _cuentasEscaneadasNotifier = ValueNotifier([]);
  final Set<String> _codigosEscaneados = {};
  bool _procesando = false;
  DateTime? _lastScanTime;
  bool _flashEncendido = false;
  bool _enviando = false;
  File? _fotoEvidencia;
  Position? _posicion;

  bool _escanerActivo = true;

  late AnimationController _animationController;
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();

  final MobileScannerController controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates, // Evitar duplicados
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  final AudioPlayer _audioPlayer = AudioPlayer();
  final ImagePicker _imagePicker = ImagePicker();

  final AuthService authService = getIt<AuthService>();

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300), // Más rápido
      vsync: this,
    );

    // Iniciar animación inmediatamente
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _animationController.forward();
    });

    // Obtener ubicación al iniciar para tenerla lista
    _obtenerCoordenadas();
    authService.addListener(_onAuthChanged);
  }

  void _onAuthChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onDetectQR(BarcodeCapture capture) async {
    if (_procesando || !_escanerActivo) return;

    final now = DateTime.now();
    // Debounce más rápido
    if (_lastScanTime != null && now.difference(_lastScanTime!).inMilliseconds < 600) {
      return;
    }

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isNotEmpty) {
      final Barcode barcode = barcodes.first;
      final String? code = barcode.rawValue;

      if (code != null && code.isNotEmpty && !_codigosEscaneados.contains(code)) {
        _codigosEscaneados.add(code);
        _lastScanTime = now;

        debugPrint("QR Detectado (Edificio): $code");

        setState(() {
          _procesando = true;
          _escanerActivo = false;
        });

        try {
          final resultado = await QRServicio.procesarQR(code);

          if (resultado.isNotEmpty && !resultado.startsWith("ERROR")) {
            if (!_cuentasEscaneadasNotifier.value.contains(resultado)) {
              final newList = List<String>.from(_cuentasEscaneadasNotifier.value)
                ..insert(0, resultado);
              _cuentasEscaneadasNotifier.value = newList;
              _listKey.currentState?.insertItem(0, duration: const Duration(milliseconds: 200));

              // Sonido de éxito
              _audioPlayer.play(AssetSource('sounds/beep.mp3'));

              _mostrarFeedbackRapido("✓ Cuenta agregada");
              debugPrint("QR agregado: $resultado");
            } else {
              _mostrarFeedbackRapido("⚠ Ya escaneada");
            }
          } else {
            _mostrarFeedbackRapido("❌ QR inválido");
          }
        } catch (e) {
          _mostrarFeedbackRapido("❌ Error QR");
        } finally {
          setState(() {
            _procesando = false;
            _escanerActivo = true;
          });
        }
      }
    }
  }

  void _toggleFlash() {
    setState(() {
      _flashEncendido = !_flashEncendido;
    });
    controller.toggleTorch();
  }

  void _mostrarFeedbackRapido(String mensaje) {
    if (!mounted) return;

    // Feedback visual rápido sin SnackBar pesado
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        duration: const Duration(milliseconds: 800),
        behavior: SnackBarBehavior.floating,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    );
  }

  void _mostrarError(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _eliminarCuenta(int index) {
    final currentList = List<String>.from(_cuentasEscaneadasNotifier.value);
    final cuenta = currentList.removeAt(index);

    _listKey.currentState?.removeItem(
      index,
      (context, animation) => SizeTransition(
        sizeFactor: animation,
        child: Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            dense: true,
            title: Text(cuenta),
          ),
        ),
      ),
      duration: const Duration(milliseconds: 200),
    );

    _cuentasEscaneadasNotifier.value = currentList;
    _mostrarFeedbackRapido("🗑️ Cuenta eliminada");
  }

  Future<void> _tomarFotoEvidencia() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1920,
        imageQuality: 80, // Calidad optimizada
      );

      if (picked != null) {
        final File file = File(picked.path);

        // Guardar en galería en segundo plano
        guardarImagenEnTelefono(file, enGaleria: true);

        setState(() {
          _fotoEvidencia = file;
        });

        _mostrarFeedbackRapido("📸 Foto tomada");

        // Si no tenemos ubicación, intentar obtenerla
        if (_posicion == null) {
          _obtenerCoordenadas();
        }
      }
    } catch (e) {
      _mostrarError('Error al tomar foto: $e');
    }
  }

  Future<void> _obtenerCoordenadas() async {
    if (_posicion != null) return;

    _mostrarFeedbackRapido("📍Buscando GPS...");

    try {
      bool servicioHabilitado = await Geolocator.isLocationServiceEnabled();
      if (!servicioHabilitado) {
        _mostrarError("Servicio de ubicación desactivado.");
        return;
      }

      LocationPermission permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
        if (permiso == LocationPermission.denied) {
          _mostrarError("Permiso de ubicación denegado.");
          return;
        }
      }

      if (permiso == LocationPermission.deniedForever) {
        _mostrarError("Permiso denegado permanentemente.");
        return;
      }

      final LocationSettings locationSettings;
      if (Platform.isAndroid) {
        locationSettings = AndroidSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 20),
          forceLocationManager: true,
        );
      } else {
        locationSettings = const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        );
      }

      Position? newPosition;
      try {
        newPosition = await Geolocator.getCurrentPosition(
          locationSettings: locationSettings,
        );
      } on TimeoutException {
        newPosition = await Geolocator.getLastKnownPosition();
        if (newPosition == null) {
          _mostrarError('Tiempo agotado para GPS. Intente de nuevo.');
          return;
        }
      }

      setState(() => _posicion = newPosition);
      _mostrarFeedbackRapido("✅ Ubicación GPS obtenida");
    } catch (e) {
      _mostrarError('No se pudo obtener la ubicación.');
      debugPrint('Error en _obtenerCoordenadas: $e');
    }
  }

  void _finalizarEntrega() async {
    if (_cuentasEscaneadasNotifier.value.isEmpty) {
      _mostrarError("No hay cuentas escaneadas");
      return;
    }

    if (_fotoEvidencia == null) {
      _mostrarError("Debe tomar la foto de evidencia");
      return;
    }

    if (_posicion == null) {
      _mostrarError("No se ha podido obtener la ubicación GPS");
      _obtenerCoordenadas(); // Reintentar obtener la ubicación
      return;
    }

    if (!mounted) return;
    final confirmado = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text("¿Finalizar entrega?"),
            content: Text("Enviar ${_cuentasEscaneadasNotifier.value.length} cuentas escaneadas"),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text("Cancelar"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text("Enviar"),
              ),
            ],
          ),
        ) ??
        false;

    if (confirmado) {
      _procesarEnvioEdificio();
    }
  }

  Future<void> _procesarEnvioEdificio() async {
    setState(() => _enviando = true);

    try {
      final apiService = getIt<ServicioApi>();
      final entregaData = EntregaEdificioData(
        cuentas: _cuentasEscaneadasNotifier.value,
        fotoPath: _fotoEvidencia!.path,
        latitud: _posicion!.latitude,
        longitud: _posicion!.longitude,
        precision: _posicion!.accuracy,
        fechaRegistro: DateTime.now().toIso8601String(),
      );
      final resultado = await apiService.registrarEntregaEdificio(entregaEdificioData: entregaData);

      if (resultado['local'] == true) {
        _mostrarFeedbackRapido("📱 Entrega guardada localmente");
      } else {
        _mostrarFeedbackRapido("✅ Entrega enviada al servidor");
      }

      _mostrarResumenEntrega();
    } catch (e) {
      _mostrarError("❌ Error: No se pudo guardar ni enviar");
      debugPrint("Error en _procesarEnvioEdificio: $e");
      setState(() => _enviando = false); // Restablecer en caso de error
    }
  }

  void _mostrarResumenEntrega() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text("Entrega Completada"),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("${_cuentasEscaneadasNotifier.value.length} cuentas enviadas"),
            const SizedBox(height: 8),
            if (_posicion != null)
              Text(
                ' Con ubicación GPS',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _limpiarLista();
            },
            child: const Text("Nuevo Escaneo"),
          ),
        ],
      ),
    );
  }

  void _limpiarLista() {
    if (_cuentasEscaneadasNotifier.value.isEmpty) {
      setState(() => _enviando = false);
      return;
    }

    final currentLength = _cuentasEscaneadasNotifier.value.length;
    final currentList = List<String>.from(_cuentasEscaneadasNotifier.value);

    for (int i = 0; i < currentLength; i++) {
      _listKey.currentState?.removeItem(
        0,
        (context, animation) => SizeTransition(
          sizeFactor: animation,
          child: Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              dense: true,
              title: Text(currentList[i]),
            ),
          ),
        ),
        duration: const Duration(milliseconds: 150),
      );
    }

    _cuentasEscaneadasNotifier.value = [];
    _codigosEscaneados.clear();

    setState(() {
      _enviando = false;
      _fotoEvidencia = null;
    });

    _mostrarFeedbackRapido("🔄 Lista limpiada");
  }

  @override
  void dispose() {
    _animationController.dispose();
    controller.dispose();
    _cuentasEscaneadasNotifier.dispose();
    _audioPlayer.dispose();
    authService.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MyAppBar(
        title: "Entrega en Edificio",
        userName: authService.userName ?? 'Usuario',
        userStatus: authService.ConnectionStatus,
        actions: [
          ValueListenableBuilder<List<String>>(
            valueListenable: _cuentasEscaneadasNotifier,
            builder: (context, cuentas, child) {
              if (cuentas.isEmpty) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.delete_sweep_rounded),
                onPressed: _limpiarLista,
                tooltip: "Limpiar lista",
              );
            },
          ),
        ],
      ),
      body: _buildScanningStep(),
      floatingActionButton: ValueListenableBuilder<List<String>>(
        valueListenable: _cuentasEscaneadasNotifier,
        builder: (context, cuentas, child) {
          if (cuentas.isEmpty) return const SizedBox.shrink();

          final puedeFinalizar = _fotoEvidencia != null && !_enviando;

          return FloatingActionButton.extended(
            onPressed: puedeFinalizar ? _finalizarEntrega : null,
            label: _enviando ? const Text("Enviando...") : const Text("Finalizar Entrega"),
            icon: _enviando
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.send),
            backgroundColor: puedeFinalizar ? Theme.of(context).colorScheme.primary : Colors.grey,
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildScanningStep() {
    return Column(
      children: [
        const _Header(),
        _buildScannerSection(),
        Expanded(child: _buildListaCuentas()),
      ],
    );
  }

  Widget _buildScannerSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      height: 220, // Altura optimizada
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            MobileScanner(
              controller: controller,
              onDetect: _onDetectQR,
            ),
            if (_procesando)
              Container(
                color: Colors.black.withAlpha((0.5 * 255).round()),
                child: const Center(child: CircularProgressIndicator()),
              ),
            CustomScannerOverlay(
              color: Theme.of(context).colorScheme.primary,
              isActive: _escanerActivo && !_procesando,
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: Icon(
                  _flashEncendido ? Icons.flash_on : Icons.flash_off,
                  color: Colors.white,
                ),
                onPressed: _toggleFlash,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withAlpha((0.4 * 255).round()),
                  padding: const EdgeInsets.all(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListaCuentas() {
    return ValueListenableBuilder<List<String>>(
      valueListenable: _cuentasEscaneadasNotifier,
      builder: (context, cuentasEscaneadas, child) {
        return Card(
          elevation: 2,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Column(
            children: [
              // Header con contador y botón de foto
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.list_alt, color: Theme.of(context).colorScheme.primary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      "Cuentas: ${cuentasEscaneadas.length}",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const Spacer(),
                    if (cuentasEscaneadas.isNotEmpty) _buildFotoButton(),
                  ],
                ),
              ),

              // Lista de cuentas
              Expanded(
                child: cuentasEscaneadas.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.qr_code_scanner, size: 48, color: Colors.grey),
                            SizedBox(height: 8),
                            Text("Escanee códigos QR", style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      )
                    : AnimatedList(
                        key: _listKey,
                        initialItemCount: cuentasEscaneadas.length,
                        padding: const EdgeInsets.only(bottom: 8),
                        itemBuilder: (context, index, animation) {
                          final cuenta = cuentasEscaneadas[index];
                          return SizeTransition(
                            sizeFactor: animation,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                              child: Card(
                                elevation: 1,
                                margin: EdgeInsets.zero,
                                child: ListTile(
                                  dense: true,
                                  leading: CircleAvatar(
                                    backgroundColor: Theme.of(context).colorScheme.primary,
                                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                                    radius: 14,
                                    child: Text(
                                      "${index + 1}",
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  title: Text(
                                    cuenta,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () => _eliminarCuenta(index),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFotoButton() {
    final tieneFoto = _fotoEvidencia != null;

    return IconButton(
      icon: Icon(
        tieneFoto ? Icons.photo_camera : Icons.photo_camera_outlined,
        color: tieneFoto ? Colors.green : Theme.of(context).colorScheme.primary,
      ),
      onPressed: _tomarFotoEvidencia,
      tooltip: "Tomar foto de evidencia",
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Column(
        children: [
          Icon(
            Icons.apartment,
            color: Theme.of(context).colorScheme.primary,
            size: 36,
          ),
          const SizedBox(height: 12),
          Text(
            "Escaneo Múltiple",
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            "Escanee múltiples QR → Tome foto → Finalice",
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

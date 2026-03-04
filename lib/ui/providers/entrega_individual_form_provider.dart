import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/modelos/entrega_individual_data.dart';
import 'package:mediapp/modelos/form_status.dart';
import 'package:mediapp/services/api_service.dart';
import 'package:mediapp/services/guardar_imagen.dart';
import 'package:mediapp/services/qr_service.dart';

class EntregaIndividualFormProvider extends ChangeNotifier {
  // Controllers and Services
  final MobileScannerController scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );
  final AudioPlayer _audioPlayer = AudioPlayer();
  final ImagePicker _imagePicker = ImagePicker();

  // Form State
  String _cuenta = "";
  File? _foto;
  Position? _posicion;

  // UI State
  bool _isScanning = true;
  bool _procesandoQR = false;
  bool _flashEncendido = false;
  String _lastScannedCode = "";
  DateTime? _lastScanTime;
  bool _obteniendoUbicacion = false;
  bool _enviando = false;
  FormStatus _status = FormStatus.initial;
  String? _errorMessage;
  Map<String, dynamic>? _successData;

  // Getters
  String get cuenta => _cuenta;
  File? get foto => _foto;
  Position? get posicion => _posicion;
  bool get isScanning => _isScanning;
  bool get procesandoQR => _procesandoQR;
  bool get flashEncendido => _flashEncendido;
  bool get obteniendoUbicacion => _obteniendoUbicacion;
  bool get enviando => _enviando;
  FormStatus get status => _status;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get successData => _successData;

  // Business Logic Methods

  void onDetectQR(BarcodeCapture capture) async {
    if (!_isScanning || _procesandoQR) return;

    final now = DateTime.now();
    if (_lastScanTime != null && now.difference(_lastScanTime!).inMilliseconds < 800) {
      return;
    }

    final barcode = capture.barcodes.firstOrNull;
    if (barcode?.rawValue == null || barcode!.rawValue!.isEmpty) return;

    final code = barcode.rawValue!;
    if (code == _lastScannedCode) return;

    _lastScannedCode = code;
    _lastScanTime = now;
    _procesandoQR = true;
    _isScanning = false;
    notifyListeners();

    try {
      final resultado = await QRServicio.procesarQR(code);
      if (resultado.isNotEmpty && !resultado.startsWith("ERROR")) {
        _cuenta = resultado;
        _audioPlayer.play(AssetSource('sounds/beep.mp3'));
        obtenerCoordenadas(); // Obtener ubicación automáticamente
      } else {
        _status = FormStatus.error;
        _errorMessage = "QR inválido";
        resetScanner();
      }
    } catch (e) {
      _status = FormStatus.error;
      _errorMessage = "Error procesando QR";
      resetScanner();
    } finally {
      _procesandoQR = false;
      notifyListeners();
    }
  }

  Future<void> tomarFoto() async {
    if (_obteniendoUbicacion) return;

    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1920,
        imageQuality: 85,
      );

      if (picked != null) {
        _foto = File(picked.path);
        guardarImagenEnTelefono(_foto!, enGaleria: true);
        if (_posicion == null) {
          obtenerCoordenadas();
        }
        notifyListeners();
      }
    } catch (e) {
      _status = FormStatus.error;
      _errorMessage = 'Error al tomar foto: $e';
      notifyListeners();
    }
  }

  Future<void> obtenerCoordenadas() async {
    if (_posicion != null) return;

    _obteniendoUbicacion = true;
    notifyListeners();

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) throw 'Servicio de ubicación desactivado.';

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) throw 'Permiso de ubicación denegado.';
      }

      if (permission == LocationPermission.deniedForever) throw 'Permiso de ubicación denegado permanentemente.';

      // --- MEJORA: Configuración de GPS específica por plataforma para mayor precisión ---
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

      try {
        _posicion = await Geolocator.getCurrentPosition(
          locationSettings: locationSettings,
        );
      } on TimeoutException {
        _posicion = await Geolocator.getLastKnownPosition();
        if (_posicion == null) {
          throw 'Tiempo de espera agotado. No se pudo obtener la ubicación GPS. Verifique la señal e intente de nuevo.';
        }
      }
    } catch (e) {
      _status = FormStatus.error;
      _errorMessage = 'Error al obtener ubicación: $e';
    } finally {
      _obteniendoUbicacion = false;
      notifyListeners();
    }
  }

  Future<void> procesarEnvio() async {
    if (_cuenta.isEmpty || _foto == null || _posicion == null) {
      _status = FormStatus.error;
      _errorMessage = "Debe escanear un QR, tomar la foto y tener ubicación.";
      notifyListeners();
      return;
    }

    _enviando = true;
    _status = FormStatus.loading;
    notifyListeners();

    try {
      final apiService = getIt<ServicioApi>();
      final entregaData = EntregaIndividualData(
        cuenta: _cuenta,
        fotoPath: _foto!.path,
        latitud: _posicion!.latitude,
        longitud: _posicion!.longitude,
        precision: _posicion!.accuracy,
        fechaRegistro: DateTime.now().toIso8601String(),
      );
      _successData = await apiService.registrarEntregaIndividual(entregaData: entregaData);
      _status = FormStatus.success;
    } catch (e) {
      _status = FormStatus.error;
      _errorMessage = "Error: No se pudo guardar ni enviar. ${e.toString()}";
    } finally {
      _enviando = false;
      notifyListeners();
    }
  }

  void resetScanner() {
    _cuenta = "";
    _foto = null;
    _posicion = null;
    _enviando = false;
    _isScanning = true;
    _procesandoQR = false;
    _lastScannedCode = "";
    _lastScanTime = null;
    _status = FormStatus.initial;
    _errorMessage = null;
    _successData = null;
    notifyListeners();
  }

  void toggleFlash() {
    _flashEncendido = !_flashEncendido;
    scannerController.toggleTorch();
    notifyListeners();
  }

  @override
  void dispose() {
    scannerController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }
}

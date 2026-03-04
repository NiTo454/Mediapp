import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/services/guardar_imagen.dart';
import 'package:mediapp/modelos/form_status.dart';
import 'package:mediapp/modelos/medidor_data.dart';
import 'package:mediapp/services/api_service.dart';

class MedidoresFormProvider extends ChangeNotifier {
  // Controladores
  final TextEditingController cuentaController = TextEditingController();
  final TextEditingController medidorController = TextEditingController();
  final TextEditingController lecturaController = TextEditingController();

  // Estado del formulario
  File? _fotoFachada;
  Position? _posicion;

  // Estado de la UI
  bool _isLoadingLocation = false;
  bool _isSaving = false;
  FormStatus _status = FormStatus.initial;
  String? _errorMessage;
  Map<String, dynamic>? _successData;

  // Getters
  File? get fotoFachada => _fotoFachada;
  Position? get posicion => _posicion;
  bool get isLoadingLocation => _isLoadingLocation;
  bool get isSaving => _isSaving;
  FormStatus get status => _status;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get successData => _successData;

  MedidoresFormProvider(Map<String, dynamic> datosQR) {
    cuentaController.text = datosQR['cuenta']?.toString() ?? '';
    medidorController.text = datosQR['medidor']?.toString() ?? '';
  }

  Future<void> tomarFotoFachada() async {
    try {
      // Solo proceder si se obtienen las coordenadas
      await _obtenerCoordenadas();

      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.camera);

      if (picked != null) {
        final file = File(picked.path);
        try {
          await guardarImagenEnTelefono(file, enGaleria: true);
        } catch (e) {
          debugPrint('No se pudo guardar la imagen: $e');
        }
        _fotoFachada = file;
      }
    } catch (e) {
      _errorMessage = e.toString();
      _status = FormStatus.error;
    } finally {
      notifyListeners();
    }
  }

  Future<void> _obtenerCoordenadas() async {
    if (_posicion != null) return;

    _isLoadingLocation = true;
    notifyListeners();

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw 'Servicio de ubicación desactivado.';
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw 'Permiso de ubicación denegado.';
        }
      }
      if (permission == LocationPermission.deniedForever) {
        throw 'Permiso de ubicación denegado permanentemente.';
      }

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
      _errorMessage = e.toString();
      rethrow; // Relanzar para que el llamador sepa del error
    } finally {
      _isLoadingLocation = false;
      notifyListeners();
    }
  }

  Future<void> guardarRegistro({String? authToken}) async {
    if (cuentaController.text.isEmpty ||
        medidorController.text.isEmpty ||
        lecturaController.text.isEmpty ||
        _fotoFachada == null ||
        _posicion == null) {
      _status = FormStatus.error;
      _errorMessage =
          "Completa todos los campos y toma la foto con GPS antes de enviar.";
      notifyListeners();
      return;
    }

    _isSaving = true;
    _status = FormStatus.loading;
    notifyListeners();

    try {
      final medidorData = MedidorData(
        cuenta: cuentaController.text,
        medidor: medidorController.text,
        lectura: lecturaController.text,
        fotoFachadaPath: _fotoFachada!.path,
        latitud: _posicion!.latitude,
        longitud: _posicion!.longitude,
        precision: _posicion!.accuracy,
        fechaRegistro: DateTime.now().toIso8601String(),
      );
      final apiService = getIt<ServicioApi>();
      final resultado = await apiService.registrarMedidor(medidorData: medidorData);

      _status = FormStatus.success;
      _successData = resultado;
    } catch (e) {
      _status = FormStatus.error;
      _errorMessage = 'Error al guardar: ${e.toString()}';
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  void limpiarFormulario() {
    cuentaController.clear();
    medidorController.clear();
    lecturaController.clear();
    _fotoFachada = null;
    _posicion = null;
    _status = FormStatus.initial;
    _errorMessage = null;
    _successData = null;
    notifyListeners();
  }

  void limpiarFoto() {
    _fotoFachada = null;
    _posicion = null;
    notifyListeners();
  }

  @override
  void dispose() {
    cuentaController.dispose();
    medidorController.dispose();
    lecturaController.dispose();
    super.dispose();
  }
}

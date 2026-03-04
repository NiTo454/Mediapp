import 'dart:async'; // Para TimeoutException
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mediapp/services/guardar_imagen.dart';
import 'package:mediapp/modelos/form_status.dart';
import 'package:mediapp/services/api_service.dart';
import 'package:mediapp/modelos/corte_data.dart';
import 'package:mediapp/di/dependencia_injection.dart';

class CortesFormProvider extends ChangeNotifier {
  // Estado del formulario
  bool _suspensionAgua = false;
  bool _suspensionDrenaje = false;
  File? _fotoProcedimiento;
  File? _fotoCierre;
  Position? _posicion;

  // Estado de la UI
  bool _isLoadingLocation = false;
  bool _isSaving = false;
  FormStatus _status = FormStatus.initial;
  String? _errorMessage;
  Map<String, dynamic>? _successData;

  // Getters para la UI
  bool get suspensionAgua => _suspensionAgua;
  bool get suspensionDrenaje => _suspensionDrenaje;
  File? get fotoProcedimiento => _fotoProcedimiento;
  File? get fotoCierre => _fotoCierre;
  Position? get posicion => _posicion;
  bool get isLoadingLocation => _isLoadingLocation;
  bool get isSaving => _isSaving;
  FormStatus get status => _status;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get successData => _successData;

  // Setters y lógica de negocio

  void setSuspensionAgua(bool value) {
    _suspensionAgua = value;
    notifyListeners();
  }

  void setSuspensionDrenaje(bool value) {
    _suspensionDrenaje = value;
    notifyListeners();
  }

  Future<void> tomarFoto(String tipo) async {
    if (_isLoadingLocation) return;

    // Si es la foto de cierre, obtenemos la ubicación primero.
    if (tipo == 'cierre' && _posicion == null) {
      _isLoadingLocation = true;
      notifyListeners();
      try {
        await _obtenerCoordenadas();
      } catch (e) {
        _status = FormStatus.error;
        _errorMessage = e.toString();
        _isLoadingLocation = false;
        notifyListeners();
        return;
      }
      _isLoadingLocation = false;
      // Notificamos aquí para que el botón se reactive antes de abrir la cámara.
      notifyListeners();
    }

    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1920,
    );

    if (pickedFile != null) {
      final file = File(pickedFile.path);
      try {
        // Guardamos la imagen en la galería del teléfono para respaldo del usuario
        await guardarImagenEnTelefono(file, enGaleria: true);
      } catch (e) {
        // No es un error crítico, solo lo mostramos en debug
        debugPrint("No se pudo guardar la imagen en la galería: $e");
      }

      if (tipo == 'procedimiento') {
        _fotoProcedimiento = file;
      } else if (tipo == 'cierre') {
        _fotoCierre = file;
      }
      notifyListeners();
    }
  }

  Future<void> _obtenerCoordenadas() async {
    bool servicioHabilitado = await Geolocator.isLocationServiceEnabled();
    if (!servicioHabilitado) {
      throw 'Servicio de ubicación desactivado. Por favor, actívelo.';
    }

    LocationPermission permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
      if (permiso == LocationPermission.denied) {
        throw 'Permiso de ubicación denegado.';
      }
    }

    if (permiso == LocationPermission.deniedForever) {
      throw 'Permiso de ubicación denegado permanentemente. Actívelo desde la configuración.';
    }

    // --- MEJORA: Configuración de GPS específica por plataforma para mayor precisión ---
    final LocationSettings locationSettings;

    if (Platform.isAndroid) {
      locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 20), // Aumentamos el tiempo de espera
        forceLocationManager: true, // Forzamos el uso del API de GPS tradicional en Android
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
      // Si la obtención de la posición actual falla por timeout, 
      // intentamos obtener la última posición conocida como fallback.
      _posicion = await Geolocator.getLastKnownPosition();
      if (_posicion == null) {
        throw 'Tiempo de espera agotado. No se pudo obtener la ubicación GPS. Verifique la señal e intente de nuevo.';
      }
    } catch (e) {
      // Error genérico para otros problemas
      throw 'No se pudo obtener la ubicación GPS. Intente de nuevo.';
    }
  }

  Future<void> guardarRegistro({
    required String numeroCuenta,
    required String numeroMedidor,
  }) async {
    // Validaciones
    if (numeroCuenta.trim().isEmpty) {
      _status = FormStatus.error;
      _errorMessage = 'El número de cuenta es obligatorio.';
      notifyListeners();
      return;
    }
    if (!_suspensionAgua && !_suspensionDrenaje) {
      _status = FormStatus.error;
      _errorMessage = 'Debe seleccionar al menos un tipo de intervención.';
      notifyListeners();
      return;
    }
    if (_fotoCierre == null || _posicion == null) {
      _status = FormStatus.error;
      _errorMessage = 'La foto de cierre con GPS es obligatoria.';
      notifyListeners();
      return;
    }

    _isSaving = true;
    _status = FormStatus.loading;
    notifyListeners();

    try {
      final corteData = CorteData(
        numeroCuenta: numeroCuenta,
        numeroMedidor: numeroMedidor,
        suspensionAgua: _suspensionAgua,
        suspensionDrenaje: _suspensionDrenaje,
        latitud: _posicion!.latitude,
        longitud: _posicion!.longitude,
        precisionGps: _posicion!.accuracy,
        fotoProcedimientoPath: _fotoProcedimiento?.path,
        fotoCierrePath: _fotoCierre!.path,
        fechaRegistro: DateTime.now().toIso8601String(),
      );
      final apiService = getIt<ServicioApi>();
      final resultado = await apiService.registrarCorteServicio(corteData: corteData);

      _status = FormStatus.success;
      _successData = resultado;
    } catch (e) {
      _status = FormStatus.error;
      _errorMessage = 'Ocurrió un error al guardar: ${e.toString()}';
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  void limpiarFormulario() {
    _suspensionAgua = false;
    _suspensionDrenaje = false;
    _fotoProcedimiento = null;
    _fotoCierre = null;
    _posicion = null;
    _status = FormStatus.initial;
    _errorMessage = null;
    _successData = null;
    notifyListeners();
  }

  // Añadido: Método para limpiar una foto específica.
  void limpiarFoto(String tipo) {
    if (tipo == 'procedimiento') {
      _fotoProcedimiento = null;
    } else if (tipo == 'cierre') {
      _fotoCierre = null;
      // La posición GPS está ligada a la foto de cierre.
      _posicion = null;
    }
    notifyListeners();
  }
}

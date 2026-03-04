import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/modelos/form_status.dart';
import 'package:mediapp/modelos/infraestructura_data.dart';
import 'package:mediapp/services/api_service.dart';
import 'package:mediapp/services/guardar_imagen.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';

class InfraestructuraFormProvider extends ChangeNotifier {
  // Controladores y Estado del Formulario
  final TextEditingController descripcionController = TextEditingController();
  File? _fotoFactura;
  final List<File> _fotosTrabajo = [];
  Position? _posicionTrabajo;
  String? _rutaAudio;

  // Estado de la UI
  bool _obteniendoUbicacion = false;
  bool _guardando = false;
  FormStatus _status = FormStatus.initial;
  String? _errorMessage;
  Map<String, dynamic>? _successData;

  // Estado del Audio
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _grabandoAudio = false;
  bool _reproduciendoAudio = false;
  Duration _duracionGrabacion = Duration.zero;
  Timer? _timerGrabacion;
  Duration _posicionAudio = Duration.zero;

  // Getters
  File? get fotoFactura => _fotoFactura;
  List<File> get fotosTrabajo => _fotosTrabajo;
  Position? get posicionTrabajo => _posicionTrabajo;
  bool get obteniendoUbicacion => _obteniendoUbicacion;
  bool get guardando => _guardando;
  FormStatus get status => _status;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get successData => _successData;
  bool get grabandoAudio => _grabandoAudio;
  bool get reproduciendoAudio => _reproduciendoAudio;
  bool get audioGrabado => _rutaAudio != null;
  Duration get duracionGrabacion => _duracionGrabacion;
  Duration get posicionAudio => _posicionAudio;

  InfraestructuraFormProvider() {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      _reproduciendoAudio = state == PlayerState.playing;
      notifyListeners();
    });
    _audioPlayer.onPositionChanged.listen((p) {
      _posicionAudio = p;
      notifyListeners();
    });
    _audioPlayer.onPlayerComplete.listen((event) {
      _posicionAudio = Duration.zero;
      notifyListeners();
    });
  }

  // Métodos de Lógica de Negocio

  Future<void> seleccionarFoto(ImageSource source, String tipo) async {
    if (_obteniendoUbicacion) return;

    if (tipo == 'trabajo' && _fotosTrabajo.isEmpty) {
      await obtenerCoordenadas();
    }

    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
        source: source, imageQuality: 85, maxWidth: 1920);

    if (pickedFile != null) {
      final file = File(pickedFile.path);
      try {
        await guardarImagenEnTelefono(file, enGaleria: true);
      } catch (e) {
        _errorMessage = 'No se pudo guardar la imagen: $e';
        notifyListeners();
      }

      if (tipo == 'factura') {
        _fotoFactura = file;
      } else if (tipo == 'trabajo') {
        _fotosTrabajo.add(file);
      }
      notifyListeners();
    }
  }

  Future<void> obtenerCoordenadas() async {
    if (_posicionTrabajo != null) return;

    _obteniendoUbicacion = true;
    notifyListeners();
    try {
      bool servicioHabilitado = await Geolocator.isLocationServiceEnabled();
      if (!servicioHabilitado) {
        throw 'Servicio de ubicación desactivado.';
      }

      LocationPermission permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
        if (permiso == LocationPermission.denied) {
          throw 'Permiso de ubicación denegado.';
        }
      }

      if (permiso == LocationPermission.deniedForever) {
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
        _posicionTrabajo = await Geolocator.getCurrentPosition(
          locationSettings: locationSettings,
        );
      } on TimeoutException {
        _posicionTrabajo = await Geolocator.getLastKnownPosition();
        if (_posicionTrabajo == null) {
          throw 'Tiempo de espera agotado. No se pudo obtener la ubicación GPS. Verifique la señal e intente de nuevo.';
        }
      }
    } catch (e) {
      _errorMessage = 'Error al obtener ubicación: $e';
    } finally {
      _obteniendoUbicacion = false;
      notifyListeners();
    }
  }

  Future<void> iniciarGrabacion() async {
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      _errorMessage = 'Permiso de micrófono denegado.';
      notifyListeners();
      return;
    }

    try {
      final dir = await getApplicationDocumentsDirectory();
      final path = '${dir.path}/audio_infra_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _audioRecorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );

      _grabandoAudio = true;
      _rutaAudio = path;
      _duracionGrabacion = Duration.zero;
      notifyListeners();

      _timerGrabacion = Timer.periodic(const Duration(seconds: 1), (timer) {
        _duracionGrabacion += const Duration(seconds: 1);
        notifyListeners();
      });
    } catch (e) {
      _errorMessage = 'Error al iniciar grabación: $e';
      notifyListeners();
    }
  }

  Future<void> detenerGrabacion() async {
    try {
      await _audioRecorder.stop();
      _timerGrabacion?.cancel();
      _grabandoAudio = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Error al detener grabación: $e';
      notifyListeners();
    }
  }

  Future<void> borrarAudio() async {
    await _audioPlayer.stop();
    if (_rutaAudio != null) {
      final file = File(_rutaAudio!);
      if (await file.exists()) {
        await file.delete();
      }
    }
    _timerGrabacion?.cancel();
    _rutaAudio = null;
    _grabandoAudio = false;
    _duracionGrabacion = Duration.zero;
    _posicionAudio = Duration.zero;
    notifyListeners();
  }

  Future<void> reproducirAudio() async {
    if (_rutaAudio == null || !File(_rutaAudio!).existsSync()) {
      _errorMessage = 'No hay audio para reproducir';
      notifyListeners();
      return;
    }

    if (_reproduciendoAudio) {
      await _audioPlayer.pause();
    } else {
      await _audioPlayer.play(DeviceFileSource(_rutaAudio!));
    }
  }

  Future<void> guardarRegistro() async {
    if (_fotoFactura == null || _fotosTrabajo.isEmpty || _posicionTrabajo == null) {
      _status = FormStatus.error;
      _errorMessage = 'Debe agregar todas las fotos y obtener la ubicación.';
      notifyListeners();
      return;
    }

    _guardando = true;
    _status = FormStatus.loading;
    notifyListeners();

    try {
      final apiService = getIt<ServicioApi>();
      final infraestructuraData = InfraestructuraData(
        fotoFacturaPath: _fotoFactura!.path,
        fotosTrabajo: _fotosTrabajo.map((f) => f.path).toList(),
        descripcion: descripcionController.text,
        latitud: _posicionTrabajo!.latitude,
        longitud: _posicionTrabajo!.longitude,
        rutaAudioPath: _rutaAudio,
        fechaRegistro: DateTime.now().toIso8601String(),
      );
      _successData = await apiService.registrarInfraestructura(infraestructuraData: infraestructuraData);
      _status = FormStatus.success;
    } catch (e) {
      _status = FormStatus.error;
      _errorMessage = 'Error: No se pudo guardar el registro. ${e.toString()}';
    } finally {
      _guardando = false;
      notifyListeners();
    }
  }

  void limpiarFormulario() {
    borrarAudio();
    descripcionController.clear();
    _fotoFactura = null;
    _fotosTrabajo.clear();
    _posicionTrabajo = null;
    _guardando = false;
    _status = FormStatus.initial;
    _errorMessage = null;
    _successData = null;
    notifyListeners();
  }

  void eliminarFotoTrabajo(int index) {
    _fotosTrabajo.removeAt(index);
    if (_fotosTrabajo.isEmpty) {
      _posicionTrabajo = null;
    }
    notifyListeners();
  }

  void eliminarFotoFactura() {
    _fotoFactura = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _timerGrabacion?.cancel();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    descripcionController.dispose();
    super.dispose();
  }
}

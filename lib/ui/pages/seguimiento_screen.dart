// lib/screens/seguimiento_screen.dart
import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:convert'; // +++ IMPORTANTE
import 'package:http/http.dart' as http; // +++ IMPORTANTE
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // Para defaultTargetPlatform
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mapbox;
import 'package:intl/intl.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/services/api_service.dart';
import 'package:mediapp/services/auth_service.dart';
import 'package:mediapp/services/location_sync_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:mediapp/services/notificaciones_service.dart';

// Widget para el marcador de usuario
class UserMarkerWidget extends StatelessWidget {
  final String userName;
  final String userId;
  final Color color;

  const UserMarkerWidget({
    super.key,
    required this.userName,
    required this.userId,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.fmd_good,
          color: color,
          size: 35,
          shadows: const [Shadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(
            color: Colors.white70,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.black12, width: 1),
          ),
          child: Text(
            _getInitials(userName),
            style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 10),
          ),
        ),
      ],
    );
  }

  String _getInitials(String name) {
    final parts = name.split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.length >= 2 ? name.substring(0, 2).toUpperCase() : name;
  }
}

class SeguimientoScreen extends StatefulWidget {
  const SeguimientoScreen({super.key});

  @override
  State<SeguimientoScreen> createState() => _SeguimientoScreenState();
}

class _SeguimientoScreenState extends State<SeguimientoScreen> with TickerProviderStateMixin {
  // Controlador del mapa
  mapbox.MapboxMap? _mapboxMap;
  // Eliminado: bool _isMapCreated = false; // No se usa

  // Servicios
  final ServicioApi _apiService = getIt<ServicioApi>();
  final LocationSyncService _locationSyncService = getIt<LocationSyncService>();
  final AuthService _authService = getIt<AuthService>();

  // Estado
  Position? _currentPosition;
  bool _isLoading = true;
  String _errorMessage = '';
  bool _hasLocationPermission = false;
  bool _autoCenter = true;
  bool _autoRotate = false; // +++ NUEVO: Estado para rotación automática
  bool _isSatellite = false;
  bool _is3D = false;
  bool _isSocketConnected = false; // +++ MEJORA: Estado visual de conexión

  String? _currentAddress; // +++ NUEVO: Para mostrar la dirección actual

  // Historial
  bool _isShowingHistory = false;
  final Map<String, Color> _userColors = {};
  final Random _random = Random();

  // Streams
  StreamSubscription<Position>? _positionStream;
  StreamSubscription<Map<String, dynamic>>? _otherUsersStreamSubscription;
  StreamSubscription<bool>? _connectionStatusSubscription;

  // Managers
  mapbox.PointAnnotationManager? _pointAnnotationManager;
  mapbox.PolylineAnnotationManager? _polylineAnnotationManager;

  mapbox.PointAnnotation? _currentUserAnnotation;
  final Map<String, mapbox.PointAnnotation> _otherUserAnnotations = {};
  // Mapa auxiliar para saber a qué usuario pertenece cada anotación al hacer clic
  final Map<String, String> _annotationIdToUserId = {};
  final List<mapbox.PointAnnotation> _registroAnnotations = [];
  // +++ NUEVO: Lista para marcadores de ruta (Inicio/Fin)
  final List<mapbox.PointAnnotation> _routeMarkers = [];
  // +++ MEJORA: Almacenar posiciones para navegación y seguimiento
  final Map<String, mapbox.Position> _userPositions = {};
  // +++ MEJORA: Almacenar velocidad de usuarios
  final Map<String, String> _userNames = {}; // +++ NUEVO: Almacenar nombres de usuario
  final Map<String, double> _userSpeeds = {};
  String _transportMode = 'driving'; // +++ NUEVO: Estado para el modo de transporte
  String? _followingUserId; // ID del usuario que estamos siguiendo

  // Chat y Emergencia
  final List<Map<String, dynamic>> _chatMessages = [];
  final TextEditingController _chatController = TextEditingController();

  // Batería
  final Battery _battery = Battery();
  final Map<String, int> _userBatteryLevels = {};
  Timer? _batteryTimer;
  // Controladores de animación para marcadores
  final Map<String, AnimationController> _markerControllers = {};
  // Variables para "Escribiendo..."
  final Set<String> _typingUsers = {};
  Timer? _typingDebounce;
  bool _isLocalTyping = false;

  @override
  void initState() {
    super.initState();
    // Cargar variables de entorno
    dotenv.load();

    final mapboxToken = dotenv.env['MAPBOX_TOKEN'] ?? '';
    mapbox.MapboxOptions.setAccessToken(mapboxToken);

    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await _checkLocationPermission();
    if (_hasLocationPermission) {
      _connectToSyncService();
      _startLocationUpdates();
      _startBatteryReporting();
    }
  }

  Future<void> _checkLocationPermission() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _errorMessage = 'El servicio de ubicación está desactivado.';
          _isLoading = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _errorMessage = 'Los permisos de ubicación fueron denegados.';
            _isLoading = false;
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _errorMessage = 'Los permisos de ubicación están permanentemente denegados.';
          _isLoading = false;
        });
        return;
      }

      setState(() {
        _hasLocationPermission = true;
        _errorMessage = '';
      });

      // +++ FIX: Intentar obtener la última posición conocida primero (rápido)
      try {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null && mounted) {
          setState(() {
            _currentPosition = lastKnown;
            _isLoading = false;
          });
        }
      } catch (e) {
        debugPrint('Error obteniendo última posición conocida: $e');
      }

      // +++ FIX: Obtener posición actual con timeout para evitar bloqueo infinito
      try {
        final initialPosition = await Geolocator.getCurrentPosition().timeout(
          const Duration(seconds: 5),
        );
        if (mounted) {
          setState(() {
            _currentPosition = initialPosition;
            _isLoading = false;
          });
          _getAddressFromCoordinates(initialPosition); // +++ NUEVO: Obtener dirección inicial
        }
      } catch (e) {
        debugPrint('Timeout o error al obtener posición inicial: $e');
        // Si falló y seguimos cargando, terminamos la carga para mostrar el mapa
        if (mounted && _isLoading) {
          setState(() => _isLoading = false);
        }
      }

      _moveCameraToCurrentPosition();
    } catch (e) {
      setState(() {
        _errorMessage = 'Error al inicializar ubicación: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _chatController.dispose();
    _otherUsersStreamSubscription?.cancel();
    _connectionStatusSubscription?.cancel();
    _locationSyncService.disconnect();
    _batteryTimer?.cancel();
    // Limpiar controladores de animación
    for (final controller in _markerControllers.values) {
      controller.dispose();
    }
    _typingDebounce?.cancel();
    super.dispose();
  }

  Color _getColorForUser(String userId) {
    if (_userColors.containsKey(userId)) {
      return _userColors[userId]!;
    }
    final nuevoColor = HSLColor.fromAHSL(1.0, _random.nextDouble() * 360, 0.85, 0.7).toColor();
    _userColors[userId] = nuevoColor;
    return nuevoColor;
  }

  void _connectToSyncService() async {
    try {
      final token = await _authService.getToken();
      if (token != null) {
        // 1. Configurar listeners PRIMERO para no perder eventos
        _connectionStatusSubscription = _locationSyncService.connectionStatusStream.listen((
          isConnected,
        ) {
          if (mounted) setState(() => _isSocketConnected = isConnected);
          if (isConnected) {
            _locationSyncService.send('get_chat_history', {});
            // +++ FIX: Enviar ubicación actual al conectar para no esperar al siguiente movimiento
            if (_currentPosition != null) {
              _locationSyncService.sendLocation(_currentPosition!);
            }
          }
        });

        // 2. Verificar estado inicial (por si ya estaba conectado por el background service)
        if (_locationSyncService.isConnected) {
          if (mounted) setState(() => _isSocketConnected = true);
          _locationSyncService.send('get_chat_history', {});
          // +++ FIX: Enviar ubicación inicial si ya está conectado
          if (_currentPosition != null) {
            _locationSyncService.sendLocation(_currentPosition!);
          }
        }

        // 3. Conectar y escuchar usuarios
        _locationSyncService.connect(token);
        _otherUsersStreamSubscription = _locationSyncService.otherUsersStream.listen(
          _updateOtherUserLocation,
        );
      }
    } catch (e) {
      debugPrint('Error conectando al servicio de sincronización: $e');
    }
  }

  void _startBatteryReporting() {
    // Enviar nivel inicial y luego cada 2 minutos para no saturar
    _sendBatteryLevel();
    _batteryTimer = Timer.periodic(const Duration(minutes: 2), (_) => _sendBatteryLevel());
  }

  Future<void> _sendBatteryLevel() async {
    try {
      final level = await _battery.batteryLevel;
      _locationSyncService.send('device_health', {'batteryLevel': level});
    } catch (e) {
      debugPrint('Error obteniendo nivel de batería: $e');
    }
  }

  void _startLocationUpdates() {
    _positionStream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
      ),
    ).listen(
      (Position position) {
        if (!mounted) return;

        // +++ MEJORA: Solo buscar dirección si la ubicación ha cambiado significativamente
        bool shouldUpdateAddress = true;
        if (_currentPosition != null) {
          final distance = Geolocator.distanceBetween(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
            position.latitude,
            position.longitude,
          );
          if (distance < 25) {
            // Umbral de 25 metros
            shouldUpdateAddress = false;
          }
        }

        setState(() {
          _currentPosition = position;
        });

        if (shouldUpdateAddress) {
          _getAddressFromCoordinates(position);
        }
        _updateCurrentUserMarker();
        // +++ FIX: Enviar ubicación también desde la pantalla activa para asegurar transmisión
        _locationSyncService.sendLocation(position);

        // +++ NUEVO: Actualizar cámara si el autocentrado está activo
        if (_autoCenter && _mapboxMap != null) {
          _mapboxMap?.easeTo(
            mapbox.CameraOptions(
              center: mapbox.Point(
                coordinates: mapbox.Position(position.longitude, position.latitude),
              ),
              bearing: _autoRotate ? position.heading : null,
            ),
            mapbox.MapAnimationOptions(duration: 1000),
          );
        }

        // +++ FIX: Actualizar ruta de navegación si nos movemos hacia el objetivo
        if (_followingUserId != null && _userPositions.containsKey(_followingUserId)) {
          _fetchRouteToUser(_userPositions[_followingUserId]!);
        }
      },
      onError: (error) {
        debugPrint('Error en stream de ubicación: $error');
        if (mounted) {
          setState(() {
            _errorMessage = 'Error en la actualización de ubicación: $error';
          });
        }
      },
    );
  }

  Future<void> _updateCurrentUserMarker() async {
    if (_currentPosition == null || _pointAnnotationManager == null) return;

    if (_currentUserAnnotation != null) {
      await _pointAnnotationManager?.delete(_currentUserAnnotation!);
      _currentUserAnnotation = null;
    }

    _currentUserAnnotation = await _pointAnnotationManager?.create(
      mapbox.PointAnnotationOptions(
        geometry: mapbox.Point(
          coordinates: mapbox.Position(_currentPosition!.longitude, _currentPosition!.latitude),
        ),
        iconImage: 'custom-marker',
        iconSize: 1.5,
        iconColor: Colors.blue.value,
      ),
    );
  }

  Future<void> _updateOtherUserLocation(Map<String, dynamic> userData) async {
    try {
      final userId = userData['userId']?.toString();
      final status = userData['status'];
      final type = userData['type']; // Leemos el tipo que agregamos en el backend

      // +++ MEJORA: Manejo de Historial de Chat
      if (type == 'chat_history') {
        final history = userData['history'] as List<dynamic>?;
        if (history != null && mounted) {
          setState(() {
            _chatMessages.clear();
            for (var msg in history) {
              // Aseguramos que isMe venga correcto o lo inferimos si tenemos el ID local
              _chatMessages.add(Map<String, dynamic>.from(msg));
            }
          });
        }
        return;
      }

      // +++ MEJORA: Manejo de Batería
      if (type == 'device_health') {
        final level = userData['batteryLevel'];
        if (userId != null && level != null) {
          final int battery = (level as num).toInt();
          setState(() {
            _userBatteryLevels[userId] = battery;
          });

          // Actualizar visualmente el marcador si existe para reflejar la batería inmediatamente
          if (_otherUserAnnotations.containsKey(userId)) {
            final annotation = _otherUserAnnotations[userId]!;
            annotation.textField = '🔋 $battery%';
            annotation.textColor = _getBatteryColor(battery).value;
            await _pointAnnotationManager?.update(annotation);
          }
        }
        return;
      }

      // +++ NUEVO: Manejo de evento "Escribiendo..."
      if (type == 'typing') {
        final fromUserName = userData['fromUserName'];
        final isTyping = userData['isTyping'] ?? false;

        if (fromUserName != null && mounted) {
          setState(() {
            if (isTyping) {
              _typingUsers.add(fromUserName);
            } else {
              _typingUsers.remove(fromUserName);
            }
          });
        }
        return;
      }

      // 1. MANEJO DE CHAT
      if (type == 'chat_message') {
        final message = userData['message'];
        final fromUser = userData['fromUserName'] ?? 'Alguien';

        if (message != null && mounted) {
          setState(() {
            _chatMessages.add({
              'fromUserName': fromUser,
              'message': message,
              'timestamp': DateTime.now().toIso8601String(),
              'isMe': false,
            });
          });

          // Notificación visual (SnackBar) cuando llega un mensaje
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.chat, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(child: Text('$fromUser: $message')),
                ],
              ),
              backgroundColor: Colors.blueAccent,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
              action: SnackBarAction(
                label: 'VER',
                textColor: Colors.white,
                onPressed: _showChatWindow,
              ),
            ),
          );
        }
        return; // Terminamos aquí, no es una actualización de ubicación
      }

      if (userId == null && status == null) return;

      // +++ NUEVO: Manejo de Alertas de Emergencia
      if (status == 'emergency' || type == 'emergency_alert') {
        final userName = userData['userName'] ?? 'Usuario';

        // +++ MEJORA: Mover cámara al usuario en emergencia si trae coordenadas
        final alertLat = (userData['lat'] as num?)?.toDouble();
        final alertLng = (userData['lng'] as num?)?.toDouble();

        if (alertLat != null && alertLng != null && _mapboxMap != null) {
          _mapboxMap?.flyTo(
            mapbox.CameraOptions(
              center: mapbox.Point(coordinates: mapbox.Position(alertLng, alertLat)),
              zoom: 16.0,
            ),
            mapbox.MapAnimationOptions(duration: 2000),
          );
        }

        // +++ MEJORA: Reproducir sonido de alarma y mostrar notificación
        FlutterRingtonePlayer().playAlarm(looping: true, volume: 1.0, asAlarm: true);
        NotificacionesService().mostrarNotificacionEmergencia(
          '🚨 EMERGENCIA: $userName',
          'El usuario ha activado el botón de pánico.',
        );

        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false, // Obligar a interactuar para detener la alarma
            builder: (context) => AlertDialog(
              title: const Text('🚨 ALERTA DE EMERGENCIA 🚨'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 60),
                  const SizedBox(height: 10),
                  Text(
                    '$userName ha activado el botón de pánico.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  const Text('Verifique su ubicación en el mapa inmediatamente.'),
                ],
              ),
              backgroundColor: Colors.red.shade50,
              actions: [
                TextButton(
                  onPressed: () {
                    FlutterRingtonePlayer().stop(); // Detener sonido al confirmar
                    Navigator.pop(context);
                  },
                  child: const Text('ENTENDIDO', style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
          );
        }
        // Continuamos para actualizar su marcador en el mapa
      }

      if (status == 'offline') {
        final userName = userData['userName'] ?? 'Usuario';
        final disconnectedAtStr = userData['disconnectedAt'];
        String textoHora = "hace un momento";
        if (disconnectedAtStr != null) {
          try {
            final tiempoDesconexion = DateTime.parse(disconnectedAtStr).toLocal();
            textoHora = DateFormat.jm().format(tiempoDesconexion);
          } catch (e) {
            debugPrint("Error al parsear fecha: $e");
          }
        }

        // +++ MEJORA: Dejar de seguir automáticamente si el usuario se desconecta
        if (_followingUserId == userId) {
          setState(() => _followingUserId = null);
          _polylineAnnotationManager?.deleteAll(); // Limpiar ruta
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$userName se desconectó a las $textoHora.'),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }

        // Eliminar marcador
        if (_otherUserAnnotations.containsKey(userId)) {
          _markerControllers[userId]?.dispose();
          _markerControllers.remove(userId);
          await _pointAnnotationManager?.delete(_otherUserAnnotations[userId]!);
          _otherUserAnnotations.remove(userId);
          // Limpiar referencia de ID
          _annotationIdToUserId.removeWhere((key, value) => value == userId);
        }
        _userColors.remove(userId);
        _userNames.remove(userId); // Limpiar nombre del usuario desconectado
        return;
      }

      final lat = (userData['lat'] as num?)?.toDouble();
      final lng = (userData['lng'] as num?)?.toDouble();
      // Eliminado: final userName = userData['userName'] ?? 'Usuario'; // No se usa
      if (lat == null || lng == null) return;

      if (userId == null) return; // Validación crítica para evitar errores de nulidad abajo

      // +++ MEJORA: Guardar nombre de usuario
      final userName = userData['userName'] as String? ?? 'Usuario Desconocido';
      _userNames[userId] = userName;
      final userColor = _getColorForUser(userId);
      final batteryLevel = _userBatteryLevels[userId];
      final String batteryText = batteryLevel != null ? '🔋 $batteryLevel%' : '';

      // +++ MEJORA: Guardar velocidad si está disponible
      final speed = (userData['speed'] as num?)?.toDouble();
      if (speed != null) _userSpeeds[userId] = speed;

      // +++ MEJORA: Guardar posición para navegación
      _userPositions[userId] = mapbox.Position(lng, lat); // Ahora userId es seguro (String)

      // +++ MEJORA: Lógica de "Seguir Usuario"
      if (_followingUserId == userId && _mapboxMap != null) {
        _mapboxMap?.flyTo(
          mapbox.CameraOptions(
            center: mapbox.Point(coordinates: mapbox.Position(lng, lat)),
            zoom: 16.0, // Zoom un poco más cercano al seguir
          ),
          mapbox.MapAnimationOptions(duration: 800), // Animación suave
        );
        _fetchRouteToUser(mapbox.Position(lng, lat)); // +++ MEJORA: Actualizar ruta calle por calle
      }

      // +++ MEJORA: Actualizar marcador existente en lugar de borrar y crear (evita parpadeo)
      if (_otherUserAnnotations.containsKey(userId)) {
        final annotation = _otherUserAnnotations[userId]!;

        // Animación suave de movimiento
        final startLat = annotation.geometry.coordinates.lat.toDouble();
        final startLng = annotation.geometry.coordinates.lng.toDouble();

        // Cancelar animación previa si existe para este usuario
        _markerControllers[userId]?.dispose();

        final controller = AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1500), // Duración para suavizar el movimiento
        );
        _markerControllers[userId] = controller;

        final latTween = Tween<double>(begin: startLat, end: lat);
        final lngTween = Tween<double>(begin: startLng, end: lng);

        controller.addListener(() {
          if (!mounted) return;
          final currLat = latTween.evaluate(controller);
          final currLng = lngTween.evaluate(controller);
          annotation.geometry = mapbox.Point(coordinates: mapbox.Position(currLng, currLat));
          _pointAnnotationManager?.update(annotation);
        });

        // Actualizar texto de batería
        annotation.textField = batteryText;
        if (batteryLevel != null) {
          annotation.textColor = _getBatteryColor(batteryLevel).value;
        }

        controller.forward();
      } else {
        // Crear nuevo si no existe
        final annotation = await _pointAnnotationManager?.create(
          mapbox.PointAnnotationOptions(
            geometry: mapbox.Point(coordinates: mapbox.Position(lng, lat)),
            iconImage: 'custom-marker',
            iconSize: 1.5,
            iconColor: userColor.value,
            // Configuración de texto para batería visible siempre
            textField: batteryText,
            textSize: 12.0,
            // CORREGIDO: textOffset debe ser List<double>
            textOffset: [0.0, 1.8], // List<double> no ScreenCoordinate
            textColor:
                batteryLevel != null ? _getBatteryColor(batteryLevel).value : Colors.black.value,
            textHaloColor: Colors.white.value, // Borde blanco para mejor lectura
            textHaloWidth: 1.5,
          ),
        );
        if (annotation != null) {
          _otherUserAnnotations[userId] = annotation;
          _annotationIdToUserId[annotation.id] = userId;
        }
      }
    } catch (e) {
      debugPrint('Error actualizando ubicación de usuario: $e');
    }
  }

  Future<void> _recargarDatos() async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Recargando datos del mapa...'), duration: Duration(seconds: 1)),
    );
    await _cargarRegistrosCercanos();
  }

  Future<void> _showHistoryRoute() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
      helpText: 'Selecciona un día para ver la ruta',
      cancelText: 'Cancelar',
      confirmText: 'Ver ruta',
    );
    if (pickedDate == null) return;

    setState(() {
      _isLoading = true;
      _isShowingHistory = true;
    });

    try {
      final fechaInicio = DateTime(pickedDate.year, pickedDate.month, pickedDate.day, 0, 0, 0);
      final fechaFin = DateTime(pickedDate.year, pickedDate.month, pickedDate.day, 23, 59, 59);

      final routePoints = await _apiService.getHistorialUbicaciones(fechaInicio, fechaFin);

      if (routePoints.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se encontró ruta para la fecha seleccionada.'),
              duration: Duration(seconds: 3),
            ),
          );
        }
        _clearHistory();
        return;
      }

      // Crear línea de ruta
      final lineCoordinates = <mapbox.Position>[];
      for (final point in routePoints) {
        if (point.point is Map) {
          final coords = point.point as Map;
          lineCoordinates.add(
            mapbox.Position(
              coords['longitude'] ?? coords['lng'] ?? 0.0,
              coords['latitude'] ?? coords['lat'] ?? 0.0,
            ),
          );
        }
      }

      if (lineCoordinates.length >= 2) {
        await _polylineAnnotationManager?.deleteAll();
        await _polylineAnnotationManager?.create(
          mapbox.PolylineAnnotationOptions(
            geometry: mapbox.LineString(coordinates: lineCoordinates),
            lineColor: Colors.purple.value,
            lineWidth: 4.0,
          ),
        );

        // Ajustar cámara a la ruta
        _fitBounds(lineCoordinates);
      }

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error al cargar la ruta histórica: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error al cargar la ruta histórica.'),
            duration: Duration(seconds: 3),
          ),
        );
      }
      _clearHistory();
    }
  }

  Future<void> _clearHistory() async {
    await _polylineAnnotationManager?.deleteAll();
    setState(() {
      _isShowingHistory = false;
    });
    if (_currentPosition != null) {
      _moveCameraToCurrentPosition();
    }
  }

  Future<void> _moveCameraToCurrentPosition() async {
    if (_currentPosition == null || _mapboxMap == null) return;

    // Si estaba siguiendo a alguien, limpiar la ruta
    if (_followingUserId != null) {
      await _polylineAnnotationManager?.deleteAll();
      // +++ NUEVO: Limpiar marcadores de ruta
      if (_pointAnnotationManager != null) {
        for (var annotation in _routeMarkers) {
          await _pointAnnotationManager!.delete(annotation);
        }
        _routeMarkers.clear();
      }
    }

    setState(() {
      _followingUserId = null; // Dejar de seguir a otros si me centro a mí mismo
      _autoCenter = true;
    });

    final cameraOptions = mapbox.CameraOptions(
      center: mapbox.Point(
        coordinates: mapbox.Position(_currentPosition!.longitude, _currentPosition!.latitude),
      ),
      zoom: 15.0,
      pitch: 60.0, // Añadir inclinación para vista 3D
    );

    _mapboxMap?.flyTo(cameraOptions, mapbox.MapAnimationOptions(duration: 1000));
  }

  Future<void> _fitBounds(List<mapbox.Position> coordinates) async {
    if (coordinates.isEmpty || _mapboxMap == null) return;

    double minLng = coordinates[0].lng.toDouble();
    double maxLng = coordinates[0].lng.toDouble();
    double minLat = coordinates[0].lat.toDouble();
    double maxLat = coordinates[0].lat.toDouble();

    for (final coord in coordinates) {
      if (coord.lng.toDouble() < minLng) minLng = coord.lng.toDouble();
      if (coord.lng.toDouble() > maxLng) maxLng = coord.lng.toDouble();
      if (coord.lat.toDouble() < minLat) minLat = coord.lat.toDouble();
      if (coord.lat.toDouble() > maxLat) maxLat = coord.lat.toDouble();
    }

    final bounds = mapbox.CoordinateBounds(
      southwest: mapbox.Point(coordinates: mapbox.Position(minLng, minLat)),
      northeast: mapbox.Point(coordinates: mapbox.Position(maxLng, maxLat)),
      infiniteBounds: false,
    );

    final cameraOptions = await _mapboxMap?.cameraForCoordinateBounds(
      bounds,
      mapbox.MbxEdgeInsets(top: 50, left: 50, bottom: 50, right: 50),
      null,
      null,
      null,
      null,
    );

    if (cameraOptions != null) {
      _mapboxMap?.flyTo(cameraOptions, mapbox.MapAnimationOptions(duration: 1000));
    }
  }

  Future<void> _cargarRegistrosCercanos() async {
    if (_currentPosition == null || _pointAnnotationManager == null) return;

    try {
      final tieneConexion = await _apiService.tieneConexion();
      if (!tieneConexion) return;

      final registros = await _apiService.obtenerRegistrosCercanos(
        latitud: _currentPosition!.latitude,
        longitud: _currentPosition!.longitude,
        radio: 500,
      );

      // Eliminar marcadores antiguos
      for (final annotation in _registroAnnotations) {
        await _pointAnnotationManager?.delete(annotation);
      }
      _registroAnnotations.clear();

      // Agregar nuevos marcadores
      for (final registro in registros) {
        final coordenadas = registro['ubicacion']['coordinates'];
        final lng = coordenadas[0] as double;
        final lat = coordenadas[1] as double;
        final tipo = registro['tipo'] ?? 'Registro'; // No se usa
        final cuenta = registro['numero_cuenta'] ?? 'N/A'; // No se usa

        final annotation = await _pointAnnotationManager?.create(
          mapbox.PointAnnotationOptions(
            geometry: mapbox.Point(coordinates: mapbox.Position(lng, lat)),
            iconImage: 'location-pin',
            iconSize: 1.2,
            iconColor: Colors.red.value,
          ),
        );

        if (annotation != null) {
          _registroAnnotations.add(annotation);
        }
      }
    } catch (e) {
      debugPrint('Error al cargar registros cercanos: $e');
    }
  }

  Future<void> _addMarkerImage() async {
    if (_mapboxMap == null) return;

    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final paint = Paint()..color = Colors.white;

      // Dibujar un pin simple
      final path = Path();
      path.moveTo(32, 64);
      path.lineTo(10, 32);
      path.arcToPoint(const Offset(54, 32), radius: const Radius.circular(22), largeArc: true);
      path.lineTo(32, 64);
      path.close();

      canvas.drawPath(path, paint);

      final picture = recorder.endRecording();
      final image = await picture.toImage(64, 64);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();

      await _mapboxMap?.style.addStyleImage(
        'custom-marker',
        2.0,
        mapbox.MbxImage(width: 64, height: 64, data: bytes),
        true, // sdf = true para permitir tintado con iconColor
        [],
        [],
        null,
      );
    } catch (e) {
      debugPrint('Error al agregar imagen del marcador: $e');
    }
  }

  Future<void> _updateBuildingsLayer(bool enable) async {
    if (_mapboxMap == null) return;
    try {
      const layerId = "3d-buildings";
      final exists = await _mapboxMap!.style.styleLayerExists(layerId);

      if (enable) {
        if (!exists) {
          final layer = mapbox.FillExtrusionLayer(
            id: layerId,
            sourceId: "composite",
            sourceLayer: "building",
            minZoom: 14.0, // Mostrar edificios desde un zoom más lejano
          );
          layer.filter = [
            "==",
            ["get", "extrude"],
            "true",
          ];
          layer.fillExtrusionColor = Colors.grey.shade400.value;
          // Aumentar opacidad para que las luces y sombras sean más visibles
          layer.fillExtrusionOpacity = 0.9;
          layer.fillExtrusionHeightExpression = ["get", "height"];
          layer.fillExtrusionBaseExpression = ["get", "min_height"];
          // Agregar Oclusión Ambiental (Sombras en esquinas y base) para realismo 3D
          layer.fillExtrusionAmbientOcclusionIntensity = 0.4;
          layer.fillExtrusionAmbientOcclusionRadius = 3.0;
          // Habilitar gradiente vertical para dar volumen a las caras de los edificios
          layer.fillExtrusionVerticalGradient = true;
          await _mapboxMap?.style.addLayer(layer);
        }
      } else {
        if (exists) {
          await _mapboxMap?.style.removeStyleLayer(layerId);
        }
      }
    } catch (e) {
      debugPrint("Error actualizando capa de edificios 3D: $e");
    }
  }

  Future<void> _toggleMapStyle() async {
    setState(() {
      _isSatellite = !_isSatellite;
    });

    // Usar estilos que soportan 3D nativamente
    final styleUri = _isSatellite
        ? mapbox.MapboxStyles.SATELLITE_STREETS // Vista satelital
        : mapbox.MapboxStyles.STANDARD; // Vista estándar con 3D

    await _mapboxMap?.loadStyleURI(styleUri);
    // Al recargar el estilo, se pierden las imágenes, hay que agregarlas de nuevo
    await _addMarkerImage();
    // Configurar 3D (Terreno y Cielo) para ambos estilos
    await _setupTerrainAnd3D();
  }

  Future<void> _toggle3D() async {
    setState(() {
      _is3D = !_is3D;
    });

    final cameraState = await _mapboxMap?.getCameraState();
    if (cameraState != null) {
      _mapboxMap?.flyTo(
        mapbox.CameraOptions(
          center: cameraState.center,
          zoom: cameraState.zoom,
          pitch: _is3D ? 60.0 : 0.0,
          bearing: cameraState.bearing,
        ),
        mapbox.MapAnimationOptions(duration: 1000),
      );
    }
  }

  Future<void> _setupTerrainAnd3D() async {
    if (_mapboxMap == null) return;
    try {
      // Para versiones más recientes del SDK, verificamos si ya existe la fuente
      final sourceExists = await _mapboxMap?.style.styleSourceExists("mapbox-dem");

      if (sourceExists != true) {
        // Agregar fuente de elevación (DEM) para el relieve 3D
        await _mapboxMap?.style.addSource(
          mapbox.RasterDemSource(
            id: "mapbox-dem",
            url: "mapbox://mapbox.mapbox-terrain-dem-v1",
            tileSize: 512,
            maxzoom: 14.0,
          ),
        );
      }

      // Intentar configurar terreno usando el método correcto según la versión
      try {
        // Método moderno usando solo el sourceId como String
        await _mapboxMap?.style.setStyleTerrain("mapbox-dem");
      } catch (e) {
        debugPrint("Método setStyleTerrain no disponible: $e");
      }

      // +++ MEJORA: Agregar capa de cielo (Sky Layer) para atmósfera realista
      const skyId = "sky-layer";
      if (!(await _mapboxMap?.style.styleLayerExists(skyId) ?? false)) {
        final skyLayer = mapbox.SkyLayer(id: skyId);
        skyLayer.skyType = mapbox.SkyType.ATMOSPHERE;
        // Posición del sol en ángulo (Azimut, Altitud) para generar sombras y contraste
        skyLayer.skyAtmosphereSun = [135.0, 45.0];
        skyLayer.skyAtmosphereSunIntensity = 15.0;
        await _mapboxMap?.style.addLayer(skyLayer);
      }

      // +++ MEJORA: Gestión inteligente de edificios
      // En modo Satélite, agregamos la capa manual para ver estructuras sobre la foto.
      // En modo Estándar, NO la agregamos porque el estilo ya incluye edificios 3D optimizados (y mejores).
      if (_isSatellite) {
        await _updateBuildingsLayer(true);
      } else {
        await _updateBuildingsLayer(false);
      }
    } catch (e) {
      debugPrint('Error configurando terreno 3D: $e');
      // Fallback: solo activar edificios 3D
      await _updateBuildingsLayer(true);
    }
  }

  // +++ NUEVO: Obtener ruta de calles usando Mapbox Directions API
  Future<void> _fetchRouteToUser(mapbox.Position destination, {bool fitBounds = false}) async {
    if (_currentPosition == null || _polylineAnnotationManager == null) return;

    final start = _currentPosition!;
    final token = dotenv.env['MAPBOX_TOKEN'] ?? '';

    // Fallback: Línea recta por si falla la API o no hay ruta
    final straightLine = [
      mapbox.Position(start.longitude, start.latitude),
      destination,
    ];

    if (token.isEmpty) {
      debugPrint('MAPBOX_TOKEN no configurado. Usando línea recta.'); // +++ DEBUG
      await _drawPolyline(straightLine, fitBounds);
      return;
    }

    final url = Uri.parse(
      'https://api.mapbox.com/directions/v5/mapbox/$_transportMode/${start.longitude},${start.latitude};${destination.lng},${destination.lat}?geometries=geojson&overview=full&access_token=$token',
    );

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['routes'] != null && (data['routes'] as List).isNotEmpty) {
          final route = data['routes'][0];
          final geometry = route['geometry'];
          final coordinates = geometry['coordinates'] as List;

          final List<mapbox.Position> routePoints = coordinates.map((c) {
            final point = c as List;
            return mapbox.Position(point[0] as num, point[1] as num);
          }).toList();

          await _drawPolyline(routePoints, fitBounds);
        } else {
          debugPrint('Mapbox no devolvió rutas. Usando línea recta.'); // +++ DEBUG
          // Si no hay ruta disponible, usar línea recta
          await _drawPolyline(straightLine, fitBounds);
        }
      } else {
        debugPrint('Error Mapbox API: ${response.statusCode}. Usando línea recta.'); // +++ DEBUG
        // Si falla la API, usar línea recta
        await _drawPolyline(straightLine, fitBounds);
      }
    } catch (e) {
      debugPrint('Error obteniendo ruta: $e');
      await _drawPolyline(straightLine, fitBounds);
    }
  }

  Future<void> _drawPolyline(List<mapbox.Position> points, bool fitBounds) async {
    // Dibujar la línea solo si seguimos en modo seguimiento
    if (_followingUserId != null && mounted) {
      await _polylineAnnotationManager?.deleteAll();

      // +++ NUEVO: Limpiar marcadores de ruta anteriores
      if (_pointAnnotationManager != null) {
        for (var annotation in _routeMarkers) {
          await _pointAnnotationManager!.delete(annotation);
        }
        _routeMarkers.clear();
      }

      // Calcular distancia para color dinámico
      Color lineColor = Colors.blueAccent;
      if (points.isNotEmpty) {
        final start = points.first;
        final end = points.last;
        final distance = Geolocator.distanceBetween(
          start.lat.toDouble(),
          start.lng.toDouble(),
          end.lat.toDouble(),
          end.lng.toDouble(),
        );

        if (distance < 500) {
          lineColor = Colors.green; // Cerca (< 500m)
        } else if (distance < 2000) {
          lineColor = Colors.orange; // Media (500m - 2km)
        } else {
          lineColor = Colors.red; // Lejos (> 2km)
        }

        // +++ NUEVO: Agregar marcadores de Inicio y Fin
        if (_pointAnnotationManager != null) {
          // Inicio
          final startAnnotation = await _pointAnnotationManager!.create(
            mapbox.PointAnnotationOptions(
              geometry: mapbox.Point(coordinates: start),
              iconImage: 'custom-marker',
              iconSize: 0.8,
              iconColor: Colors.green.value, // Verde para inicio
              textField: "Inicio",
              textOffset: [0.0, -2.0],
              textColor: Colors.black.value,
              textHaloColor: Colors.white.value,
              textHaloWidth: 1.0,
            ),
          );
          if (startAnnotation != null) _routeMarkers.add(startAnnotation);

          // Fin
          final endAnnotation = await _pointAnnotationManager!.create(
            mapbox.PointAnnotationOptions(
              geometry: mapbox.Point(coordinates: end),
              iconImage: 'custom-marker',
              iconSize: 0.8,
              iconColor: Colors.red.value, // Rojo para fin
              textField: "Fin",
              textOffset: [0.0, -2.0],
              textColor: Colors.black.value,
              textHaloColor: Colors.white.value,
              textHaloWidth: 1.0,
            ),
          );
          if (endAnnotation != null) _routeMarkers.add(endAnnotation);
        }
      }

      await _polylineAnnotationManager?.create(
        mapbox.PolylineAnnotationOptions(
          geometry: mapbox.LineString(coordinates: points),
          lineColor: lineColor.value,
          lineWidth: 6.0,
          lineOpacity: 0.8,
        ),
      );

      if (fitBounds) {
        _fitBounds(points);
      }
    }
  }

  // +++ NUEVO: Obtener dirección desde coordenadas (Geocodificación Inversa)
  Future<void> _getAddressFromCoordinates(Position position) async {
    final token = dotenv.env['MAPBOX_TOKEN'] ?? '';
    if (token.isEmpty) return;

    final url = Uri.parse(
      'https://api.mapbox.com/geocoding/v5/mapbox.places/${position.longitude},${position.latitude}.json?access_token=$token&language=es&limit=1',
    );

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['features'] != null && (data['features'] as List).isNotEmpty) {
          final address = data['features'][0]['place_name'];
          if (mounted) setState(() => _currentAddress = address);
        }
      }
    } catch (e) {
      // No es un error crítico, solo lo mostramos en debug
      debugPrint('Error obteniendo dirección: $e');
    }
  }

  // +++ NUEVO: Alternar modo de transporte
  void _toggleTransportMode() {
    setState(() {
      _transportMode = _transportMode == 'driving' ? 'walking' : 'driving';
    });

    // Si estamos siguiendo a alguien, actualizar la ruta inmediatamente
    if (_followingUserId != null && _userPositions.containsKey(_followingUserId)) {
      _fetchRouteToUser(_userPositions[_followingUserId]!);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Calculando ruta ${_transportMode == 'driving' ? 'en auto' : 'caminando'}...',
          ),
          duration: const Duration(seconds: 1),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Modo cambiado a: ${_transportMode == 'driving' ? 'Auto' : 'Caminando'}'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  // +++ NUEVO: Métodos para Chat y Emergencia

  void _enviarMensajeWS(String type, Map<String, dynamic> payload) {
    try {
      _locationSyncService.send(type, payload);
      debugPrint('Enviando WS ($type): $payload');
      // Simulación local para el chat propio
      if (type == 'chat_message') {
        setState(() {
          _chatMessages.add({
            'fromUserName': 'Yo',
            'message': payload['message'],
            'timestamp': DateTime.now().toIso8601String(),
            'isMe': true,
          });
        });
      }
    } catch (e) {
      debugPrint('Error enviando mensaje WS: $e');
    }
  }

  void _handleEmergency() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿ACTIVAR EMERGENCIA?'),
        content: const Text(
          'Esto enviará una alerta crítica a todos los usuarios conectados con tu ubicación actual.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCELAR')),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(context);
              // +++ FIX: Enviar ubicación actual con la alerta
              _enviarMensajeWS('emergency_alert', {
                'lat': _currentPosition?.latitude,
                'lng': _currentPosition?.longitude,
              });
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('🚨 Alerta de emergencia enviada')));
            },
            icon: const Icon(Icons.warning_amber_rounded),
            label: const Text('ENVIAR ALERTA'),
          ),
        ],
      ),
    );
  }

  void _showChatWindow() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                color: Theme.of(context).primaryColor,
                width: double.infinity,
                child: const Text(
                  'Chat de Equipo',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: _chatMessages.length,
                  padding: const EdgeInsets.all(8),
                  itemBuilder: (context, index) {
                    final msg = _chatMessages[index];
                    final isMe = msg['isMe'] ?? false;
                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isMe ? Colors.blue[100] : Colors.grey[200],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!isMe)
                              Text(
                                msg['fromUserName'] ?? 'Anon',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                  color: Colors.black54,
                                ),
                              ),
                            Text(msg['message'] ?? ''),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _chatController,
                        decoration: const InputDecoration(
                          hintText: 'Escribe un mensaje...',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.send, color: Colors.blue),
                      onPressed: () {
                        if (_chatController.text.trim().isNotEmpty) {
                          _enviarMensajeWS('chat_message', {
                            'message': _chatController.text.trim(),
                          });
                          _chatController.clear();
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.location_off, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            if (_errorMessage.contains('permisos'))
              ElevatedButton(
                onPressed: _checkLocationPermission,
                child: const Text('Revisar Permisos'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _currentPosition == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('Seguimiento'),
            const SizedBox(width: 8),
            // +++ MEJORA: Indicador visual de conexión
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _isSocketConnected ? Colors.greenAccent : Colors.redAccent,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          // +++ NUEVO: Botón para alternar transporte
          IconButton(
            icon: Icon(_transportMode == 'driving' ? Icons.directions_car : Icons.directions_walk),
            onPressed: _toggleTransportMode,
            tooltip: 'Cambiar modo: ${_transportMode == 'driving' ? 'Auto' : 'Caminando'}',
          ),
          // Eliminados botones de historial y recarga para limpiar la UI
          PopupMenuButton<String>(
            icon: const Icon(Icons.layers),
            tooltip: 'Capas y Vista',
            onSelected: (value) {
              if (value == 'style') {
                _toggleMapStyle();
              } else if (value == '3d') {
                _toggle3D();
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'style',
                child: Row(
                  children: [
                    Icon(_isSatellite ? Icons.map : Icons.satellite_alt, color: Colors.black54),
                    const SizedBox(width: 8),
                    Text(_isSatellite ? 'Vista Mapa' : 'Vista Satélite'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: '3d',
                child: Row(
                  children: [
                    Icon(
                      _is3D ? Icons.view_in_ar_outlined : Icons.view_in_ar,
                      color: Colors.black54,
                    ),
                    const SizedBox(width: 8),
                    Text(_is3D ? 'Desactivar 3D' : 'Activar 3D'),
                  ],
                ),
              ),
            ],
          ),
          // +++ NUEVO: Botón para activar/desactivar rotación automática
          IconButton(
            icon: Icon(
              _autoRotate ? Icons.explore : Icons.explore_off,
              color: _autoRotate ? Colors.white : Colors.white70,
            ),
            onPressed: () {
              setState(() {
                _autoRotate = !_autoRotate;
                if (_autoRotate) _autoCenter = true; // Forzar centrado al activar rotación
              });
            },
            tooltip: 'Rotación automática',
          ),
          IconButton(
            icon: const Icon(Icons.my_location),
            onPressed: _currentPosition != null ? _moveCameraToCurrentPosition : null,
            tooltip: 'Centrar mi ubicación',
          ),
          IconButton(
            icon: Icon(
              _autoCenter ? Icons.gps_fixed : Icons.gps_not_fixed,
              color: _autoCenter ? Colors.white : Colors.white70,
            ),
            onPressed: () {
              setState(() => _autoCenter = !_autoCenter);
              if (_autoCenter && _currentPosition != null) {
                _moveCameraToCurrentPosition();
              }
            },
            tooltip: 'Centrado automático',
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // +++ NUEVO: Botón para cancelar la navegación
          if (_followingUserId != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: FloatingActionButton(
                heroTag: 'cancelNavBtn',
                onPressed: () {
                  _moveCameraToCurrentPosition();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Navegación cancelada')),
                  );
                },
                backgroundColor: Colors.red,
                tooltip: 'Cancelar navegación',
                child: const Icon(Icons.close),
              ),
            ),
          // +++ NUEVO: Botón para centrar en el usuario seguido
          if (_followingUserId != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: FloatingActionButton(
                heroTag: 'followCenterBtn',
                onPressed: _centerOnFollowedUser,
                backgroundColor: Theme.of(context).colorScheme.secondary,
                tooltip: 'Centrar navegación',
                child: const Icon(Icons.navigation),
              ),
            ),
          FloatingActionButton(
            heroTag: 'emergencyBtn',
            onPressed: _handleEmergency,
            backgroundColor: Colors.red,
            child: const Icon(Icons.warning_amber_rounded, size: 32),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Cargando mapa...'),
                ],
              ),
            )
          : _errorMessage.isNotEmpty
              ? _buildErrorWidget()
              : _buildMapWithOverlay(),
    );
  }

  Widget _buildMap() {
    return mapbox.MapWidget(
      key: const ValueKey("mapWidget"),
      cameraOptions: mapbox.CameraOptions(
        center: _currentPosition != null
            ? mapbox.Point(
                coordinates: mapbox.Position(
                  _currentPosition!.longitude,
                  _currentPosition!.latitude,
                ),
              )
            : mapbox.Point(coordinates: mapbox.Position(-99.1332, 19.4326)),
        zoom: 15,
        pitch: 60.0, // Vista inclinada para 3D por defecto
      ),
      styleUri: mapbox.MapboxStyles.STANDARD, // Estilo que soporta 3D
      onMapCreated: _onMapCreated,
      onCameraChangeListener: (cameraChangedEventData) {
        // Auto-center logic disabled due to API changes
      },
    );
  }

  // +++ NUEVO: Widget que apila el mapa y el panel de dirección
  Widget _buildMapWithOverlay() {
    return Stack(children: [_buildMap(), _buildAddressPanel(), _buildChatButton()]);
  }

  // +++ NUEVO: Botón de chat centrado en la parte superior
  Widget _buildChatButton() {
    return Positioned(
      top: 90, // Debajo del panel de dirección
      left: 0,
      right: 0,
      child: Center(
        child: FloatingActionButton.extended(
          heroTag: 'chatBtn',
          onPressed: _showChatWindow,
          backgroundColor: Colors.blue,
          icon: const Icon(Icons.chat),
          label: const Text('Chat'),
        ),
      ),
    );
  }

  // +++ NUEVO: Panel flotante para la dirección actual
  Widget _buildAddressPanel() {
    if (_currentAddress == null) return const SizedBox.shrink();

    return Positioned(
      top: 20, // +++ FIX: Mostrar dirección en la parte superior con más margen
      left: 20,
      right: 20,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white, // Fondo blanco para diseño más limpio
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.location_on,
                  color: Theme.of(context).primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _currentAddress!,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onMapCreated(mapbox.MapboxMap mapboxMap) async {
    _mapboxMap = mapboxMap;

    // +++ MEJORA: Configurar UI del mapa (Brújula y Escala)
    _mapboxMap?.compass.updateSettings(
      mapbox.CompassSettings(
        enabled: true,
        position: mapbox.OrnamentPosition.TOP_RIGHT,
        marginTop: 100.0,
        marginRight: 10.0,
      ),
    );
    _mapboxMap?.scaleBar.updateSettings(
      mapbox.ScaleBarSettings(
        enabled: true,
        position: mapbox.OrnamentPosition.BOTTOM_LEFT,
        marginBottom: 100.0,
        marginLeft: 10.0,
      ),
    );

    // Agregar imagen del marcador al estilo para que los pines sean visibles
    await _addMarkerImage();

    // Configurar 3D
    await _setupTerrainAnd3D();

    // Inicializar managers de anotaciones
    _pointAnnotationManager = await mapboxMap.annotations.createPointAnnotationManager();

    // CORREGIDO: Listener para clics usando la API correcta
    // Crear una clase concreta que extienda OnPointAnnotationClickListener
    final clickListener = _PointAnnotationClickListener(
      onAnnotationClick: (annotation) {
        final userId = _annotationIdToUserId[annotation.id];
        if (userId != null) {
          _showUserDetails(userId);
        }
      },
    );

    _pointAnnotationManager?.addOnPointAnnotationClickListener(clickListener);

    _polylineAnnotationManager = await mapboxMap.annotations.createPolylineAnnotationManager();

    // Actualizar marcador del usuario actual
    if (_currentPosition != null) {
      _updateCurrentUserMarker();
    }
  }

  // +++ NUEVO: Centrar cámara en la navegación (mi ubicación + ruta al destino)
  void _centerOnFollowedUser() {
    if (_followingUserId == null || _mapboxMap == null) return;

    final position = _userPositions[_followingUserId!];
    final userName = _userNames[_followingUserId!] ?? 'usuario';

    if (position != null) {
      setState(() {
        _autoCenter = true; // Activar seguimiento de mi ubicación
        _autoRotate = true; // Activar rotación automática (brújula)
      });

      if (_currentPosition != null) {
        // Modo Navegación: Zoom cercano, inclinado 60°, centrado en mí
        _mapboxMap?.flyTo(
          mapbox.CameraOptions(
            center: mapbox.Point(
                coordinates:
                    mapbox.Position(_currentPosition!.longitude, _currentPosition!.latitude)),
            zoom: 17.0,
            pitch: 60.0,
            bearing: _currentPosition!.heading, // Orientar según mi movimiento
          ),
          mapbox.MapAnimationOptions(duration: 1000),
        );
      } else {
        // Fallback: Si no tengo GPS aún, mostrar toda la ruta
        _fetchRouteToUser(position, fitBounds: true);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Navegando hacia $userName...'), duration: const Duration(seconds: 2)),
      );
    }
  }

  // +++ MEJORA: Mostrar detalles del usuario al hacer clic (DISEÑO MEJORADO)
  void _showUserDetails(String userId) {
    final position = _userPositions[userId];
    // +++ MEJORA: Obtener el nombre del usuario para mostrarlo
    final userName = _userNames[userId] ?? 'Usuario ID: $userId';

    // Calcular distancia y velocidad
    String distanceText = 'Desconocida';
    String speedText = '0 km/h';

    if (_currentPosition != null && position != null) {
      final dist = Geolocator.distanceBetween(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
        position.lat.toDouble(),
        position.lng.toDouble(),
      );
      if (dist < 1000) {
        distanceText = '${dist.toStringAsFixed(0)} m';
      } else {
        distanceText = '${(dist / 1000).toStringAsFixed(2)} km';
      }
    }

    if (_userSpeeds.containsKey(userId)) {
      // Convertir m/s a km/h
      final speedKmh = (_userSpeeds[userId]! * 3.6);
      speedText = '${speedKmh.toStringAsFixed(1)} km/h';
    }

    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.account_circle, size: 60, color: Colors.blue),
            const SizedBox(height: 10),
            Text(userName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            ListTile(
              leading: Icon(Icons.battery_std, color: _getBatteryColor(_userBatteryLevels[userId])),
              title: Text(
                _userBatteryLevels[userId] != null
                    ? 'Batería: ${_userBatteryLevels[userId]}%'
                    : 'Batería: Desconocida',
              ),
              subtitle: const Text('Estado: En línea'),
            ),
            // +++ MEJORA: Mostrar Distancia y Velocidad
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(
                  children: [
                    const Icon(Icons.speed, color: Colors.blueGrey),
                    Text(speedText, style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                Column(
                  children: [
                    const Icon(Icons.straighten, color: Colors.blueGrey),
                    Text(distanceText, style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Botón Seguir
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() {
                      _followingUserId = userId;
                      _autoCenter = false; // Desactivar autocentrado en mí mismo
                      _isShowingHistory = false; // Desactivar historial si lo hubiera
                    });
                    _polylineAnnotationManager?.deleteAll(); // Limpiar líneas previas
                    if (position != null) {
                      _fetchRouteToUser(position, fitBounds: true);
                    }
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('Siguiendo a usuario ID: $userId')));
                  },
                  icon: const Icon(Icons.center_focus_weak),
                  label: const Text('Seguir'),
                ),
                // Botón Navegar
                ElevatedButton.icon(
                  onPressed: position != null
                      ? () {
                          // +++ MEJORA: Navegación interna en lugar de Google Maps
                          Navigator.pop(context);
                          setState(() {
                            _followingUserId = userId;
                            _autoCenter = true; // <<< La cámara me seguirá a mí
                            _autoRotate = true; // <<< Y rotará con mi dirección
                            _isShowingHistory = false;
                            _transportMode = 'driving'; // Forzar modo conducción
                          });
                          _polylineAnnotationManager?.deleteAll();

                          _fetchRouteToUser(position, fitBounds: true);
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text('Navegando hacia $userName')));
                        }
                      : null,
                  icon: const Icon(Icons.directions),
                  label: const Text('Ir'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getBatteryColor(int? level) {
    if (level == null) return Colors.grey;
    if (level > 50) return Colors.green;
    if (level > 20) return Colors.orange;
    return Colors.red;
  }

  // +++ MEJORA: Abrir aplicación de mapas (Genérico)
  Future<void> _launchMaps(double lat, double lng) async {
    // Usamos URL web universal que Android/iOS interceptan para abrir la app de mapas
    final Uri mapUrl = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');

    try {
      if (!await launchUrl(mapUrl, mode: LaunchMode.externalApplication)) {
        throw 'No se pudo abrir el mapa';
      }
    } catch (e) {
      debugPrint('Error abriendo mapa: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('No se pudo abrir la aplicación de mapas.')));
      }
    }
  }

  // +++ NUEVO: Manejar lógica de "Escribiendo..."
  void _handleTyping() {
    if (!_isLocalTyping) {
      _isLocalTyping = true;
      _enviarMensajeWS('typing', {'isTyping': true});
    }

    if (_typingDebounce?.isActive ?? false) _typingDebounce!.cancel();
    _typingDebounce = Timer(const Duration(seconds: 2), () {
      _isLocalTyping = false;
      _enviarMensajeWS('typing', {'isTyping': false});
    });
  }

// +++ MEJORA: Chat en ventana flotante (Dialog) con diseño mejorado
  void _showChatDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        child: Container(
          width: double.infinity,
          height: MediaQuery.of(context).size.height * 0.6,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.chat_bubble_outline, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          'Chat de Equipo',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              // Messages List
              Expanded(
                child: Container(
                  color: Colors.grey[50],
                  child: ListView.builder(
                    itemCount: _chatMessages.length,
                    padding: const EdgeInsets.all(16),
                    itemBuilder: (context, index) {
                      final msg = _chatMessages[index];
                      final isMe = msg['isMe'] ?? false;
                      return Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.6,
                          ),
                          decoration: BoxDecoration(
                            color: isMe
                                ? Theme.of(context).primaryColor.withOpacity(0.1)
                                : Colors.white,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(12),
                              topRight: const Radius.circular(12),
                              bottomLeft: isMe ? const Radius.circular(12) : Radius.zero,
                              bottomRight: isMe ? Radius.zero : const Radius.circular(12),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 2,
                                offset: const Offset(0, 1),
                              ),
                            ],
                            border: Border.all(
                              color: isMe
                                  ? Theme.of(context).primaryColor.withOpacity(0.2)
                                  : Colors.grey.shade200,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!isMe)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    msg['fromUserName'] ?? 'Anon',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                      color: Theme.of(context).primaryColor,
                                    ),
                                  ),
                                ),
                              Text(
                                msg['message'] ?? '',
                                style: const TextStyle(fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              // Indicador de "Escribiendo..."
              if (_typingUsers.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${_typingUsers.join(", ")} está${_typingUsers.length > 1 ? "n" : ""} escribiendo...',
                    style: TextStyle(
                      color: Colors.grey[500],
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              // Input Area
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 5,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _chatController,
                        onChanged: (_) => _handleTyping(),
                        decoration: InputDecoration(
                          hintText: 'Escribe un mensaje...',
                          hintStyle: TextStyle(color: Colors.grey[400]),
                          filled: true,
                          fillColor: Colors.grey[100],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(25),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor,
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                        onPressed: () {
                          if (_chatController.text.trim().isNotEmpty) {
                            _enviarMensajeWS('chat_message', {
                              'message': _chatController.text.trim(),
                            });
                            _chatController.clear();
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Clase concreta para manejar clics en anotaciones
class _PointAnnotationClickListener extends mapbox.OnPointAnnotationClickListener {
  final Function(mapbox.PointAnnotation) onAnnotationClick;

  _PointAnnotationClickListener({required this.onAnnotationClick});

  @override
  void onPointAnnotationClick(mapbox.PointAnnotation annotation) {
    onAnnotationClick(annotation);
  }
}

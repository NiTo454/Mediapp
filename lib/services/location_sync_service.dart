// lib/services/location_sync_service.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/services/api_service.dart';
import 'package:mediapp/services/auth_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';

class LocationSyncService {
  WebSocketChannel? _channel;
  StreamController<Map<String, dynamic>> _otherUsersLocationController =
      StreamController.broadcast();
  // +++ MEJORA: Stream para estado de conexión
  final StreamController<bool> _connectionStatusController = StreamController.broadcast();
  // --- OPTIMIZACIÓN: Variables para Throttling ---
  Timer? _throttleTimer;
  Position? _lastPositionToSend;

  bool _isConnected = false;
  String? _token;

  // Stream para que la UI escuche las ubicaciones de otros usuarios
  Stream<Map<String, dynamic>> get otherUsersStream => _otherUsersLocationController.stream;
  Stream<bool> get connectionStatusStream => _connectionStatusController.stream;
  bool get isConnected => _isConnected;

  void connect(String token) {
    if (_isConnected || _channel != null) return;
    _token = token;

    if (_otherUsersLocationController.isClosed) {
      _otherUsersLocationController = StreamController.broadcast();
    }

    // --- CORRECCIÓN: Obtener la URL base del ServicioApi y adaptarla para WebSocket ---
    final apiService = getIt<ServicioApi>();
    final baseUrl = apiService.urlBase;

    // Asegurar conversión correcta de protocolo (http -> ws, https -> wss)
    String wsUrlString = baseUrl;
    if (baseUrl.startsWith('https://')) {
      wsUrlString = baseUrl.replaceFirst('https://', 'wss://');
    } else if (baseUrl.startsWith('http://')) {
      wsUrlString = baseUrl.replaceFirst('http://', 'ws://');
    }

    // +++ FIX: Eliminar barra final si existe para evitar dobles barras (//) que causan error 400
    if (wsUrlString.endsWith('/')) {
      wsUrlString = wsUrlString.substring(0, wsUrlString.length - 1);
    }

    final wsUrl = Uri.parse('$wsUrlString/ws');

    debugPrint("🔌 Intentando conectar a la URL de WebSocket: $wsUrl");

    try {
      // Usamos IOWebSocketChannel para enviar headers y configurar ping
      _channel = IOWebSocketChannel.connect(
        wsUrl,
        headers: {
          'ngrok-skip-browser-warning': 'true',
        },
        pingInterval: const Duration(seconds: 30),
      );
      _isConnected = true;
      _connectionStatusController.add(true); // Notificar conectado
      debugPrint("🔌 WebSocket inicializado.");

      _channel!.sink.add(jsonEncode({'type': 'auth', 'token': _token}));

      _channel!.stream.listen(
        (message) {
          try {
            final data = jsonDecode(message);
            final payload = data['payload'] as Map<String, dynamic>?;
            if (payload == null) return;

            // Inyectar el tipo en el payload para que la UI sepa qué hacer
            payload['type'] = data['type'];

            if (data['type'] == 'location_update') {
              payload['status'] = 'online';
              _otherUsersLocationController.add(payload);
            } else if (data['type'] == 'user_disconnected') {
              payload['status'] = 'offline';
              _otherUsersLocationController.add(payload);
            } else {
              // +++ MEJORA: Permitir pasar otros mensajes (chat, alertas, historial)
              _otherUsersLocationController.add(payload);
            }
          } catch (e) {
            debugPrint("❌ Error decodificando mensaje WS: $e");
          }
        },
        onDone: () {
          _isConnected = false;
          _connectionStatusController.add(false); // Notificar desconectado
          final int? closeCode = _channel?.closeCode; // Capturar código antes de limpiar
          _channel = null;
          // +++ MEJORA: No reconectar si el token es inválido (código 1008 del servidor)
          if (closeCode == 1008) {
            debugPrint("⛔ WebSocket: Token expirado. Intentando renovar...");
            _renewTokenAndReconnect();
          } else {
            debugPrint("🔌 WebSocket desconectado. Intentando reconectar...");
            _reconnect();
          }
        },
        onError: (error) {
          _isConnected = false;
          _connectionStatusController.add(false); // Notificar error
          _channel = null;
          debugPrint("❌ Error en WebSocket: $error. Intentando reconectar...");
          _reconnect();
        },
      );
    } catch (e) {
      debugPrint("❌ No se pudo conectar al WebSocket: $e");
      _isConnected = false;
      _connectionStatusController.add(false);
      _channel = null;
      _reconnect();
    }
  }

  void _reconnect() {
    if (_isConnected || _channel != null || _token == null) return;
    Future.delayed(const Duration(seconds: 5), () => connect(_token!));
  }

  Future<void> _renewTokenAndReconnect() async {
    try {
      final authService = getIt<AuthService>();
      // Intentar renovar el token. Asegúrate de que AuthService tenga el método refreshToken()
      final newToken = await authService.refreshToken();

      if (newToken != null) {
        debugPrint("✅ Token renovado. Reconectando WebSocket...");
        connect(newToken);
      }
    } catch (e) {
      debugPrint("❌ Error renovando token WS: $e");
    }
  }

  // --- MÉTODO MODIFICADO CON THROTTLING ---
  Future<void> sendLocation(Position position) async {
    if (!_isConnected || _channel == null) return;

    _lastPositionToSend = position;

    // Si no hay un temporizador activo, iniciamos uno.
    if (_throttleTimer?.isActive ?? false) return;

    _throttleTimer = Timer(const Duration(seconds: 5), () {
      if (_lastPositionToSend == null || !_isConnected) return;

      final locationData = {
        'type': 'location_update',
        'payload': {
          'lat': _lastPositionToSend!.latitude,
          'lng': _lastPositionToSend!.longitude,
          'speed': _lastPositionToSend!.speed, // Velocidad en m/s
          'heading': _lastPositionToSend!.heading, // Dirección en grados
          'timestamp': _lastPositionToSend!.timestamp?.toIso8601String(),
        }
      };
      debugPrint(
          "📍 Enviando ubicación WS: ${_lastPositionToSend!.latitude}, ${_lastPositionToSend!.longitude}");
      _channel!.sink.add(jsonEncode(locationData));
      _lastPositionToSend = null; // Limpiar después de enviar
    });
  }

  // --- NUEVO: Método para enviar mensajes genéricos (Chat, Emergencia, etc.) ---
  void send(String type, Map<String, dynamic> payload) {
    if (!_isConnected || _channel == null) return;

    try {
      final message = {'type': type, 'token': _token, 'payload': payload};
      _channel!.sink.add(jsonEncode(message));
    } catch (e) {
      debugPrint("❌ Error enviando mensaje WS: $e");
    }
  }

  void disconnect() {
    _otherUsersLocationController.close();
    _channel?.sink.close();
    // No cerramos _connectionStatusController aquí si planeamos reusar el servicio, o lo cerramos en dispose del GetIt
    _isConnected = false;
    _channel = null;
    _token = null;
    _throttleTimer?.cancel();
    debugPrint("🔌 WebSocket desconexión manual.");
  }
}

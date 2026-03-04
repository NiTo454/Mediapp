import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:mediapp/modelos/user_status.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/services/api_service.dart';

class AuthService with ChangeNotifier {
  final SharedPreferences _prefs;
  final Connectivity _connectivity; // 1. Añadir dependencia
  late StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;
  bool _isLoading = true;

  String? _userName;
  String? _token;
  UserConnectionStatus _connectionStatus = UserConnectionStatus.offline;

  // 2. Inyectar Connectivity en el constructor
  AuthService(this._prefs, this._connectivity) {
    // Inicia la escucha de cambios de conectividad
    _connectivitySubscription =
        _connectivity.onConnectivityChanged.listen(_updateConnectionStatusFromEvent);
    // Comprueba el estado inicial
    _connectivity.checkConnectivity().then((result) {
      _updateConnectionStatusFromEvent(result);
      _loadUserFromPrefs(); // Cargar usuario después de saber el estado de conexión
    });
  }
  String? get userName => _userName;
  String? get token => _token;

  // ignore: non_constant_identifier_names
  UserConnectionStatus get ConnectionStatus => _connectionStatus;
  bool get isLoggedIn => _userName != null;
  bool get isLoading => _isLoading;

  // NUEVA FUNCIÓN: Para actualizar el estado de la conexión
  void _updateConnectionStatusFromEvent(List<ConnectivityResult> result) {
    final hasInternet = result.isNotEmpty && !result.contains(ConnectivityResult.none);
    if ((hasInternet && _connectionStatus == UserConnectionStatus.online) ||
        (!hasInternet && _connectionStatus == UserConnectionStatus.noSignal)) {
      return; // No notificar si el estado no cambia
    }
    updateConnectionStatus(hasInternet);
  }

  void updateConnectionStatus(bool hasInternet) {
    if (isLoggedIn) {
      // Si tiene internet, está en línea. Si no, no tiene señal.
      _connectionStatus = hasInternet ? UserConnectionStatus.online : UserConnectionStatus.noSignal;
    } else {
      _connectionStatus = UserConnectionStatus.offline;
    }
    notifyListeners();
  }

  // +++ MEJORA: Aceptar credenciales para guardarlas y permitir refresh token
  Future<void> login(Map<String, dynamic> userData, {String? username, String? password}) async {
    // La respuesta completa de la API es `userData`.
    // El objeto del usuario está en la clave 'user'.
    final user = userData['user'] as Map<String, dynamic>? ?? {};
    _userName = user['nombre'] as String?;

    _token = userData['token'] as String?;
    await saveToken(_token!);
    final connectivityResult = await _connectivity.checkConnectivity();
    _updateConnectionStatusFromEvent(connectivityResult);

    // Guardar credenciales para renovación automática (Login Silencioso)
    if (username != null && password != null) {
      await _prefs.setString('saved_username', username);
      await _prefs.setString('saved_password', password);
    }

    await _saveUserToPrefs(); // Guardar el usuario y el estado de "recordarme"
    notifyListeners();
  }

  // +++ NUEVO: Método para renovar el token automáticamente
  Future<String?> refreshToken() async {
    try {
      final username = _prefs.getString('saved_username');
      final password = _prefs.getString('saved_password');

      if (username != null && password != null) {
        final apiService = getIt<ServicioApi>();
        final response = await apiService.loginUsuario(username, password);
        if (response != null && response['token'] != null) {
          final newToken = response['token'] as String;
          await saveToken(newToken);
          debugPrint("✅ Token renovado exitosamente");
          return newToken;
        }
      }
    } catch (e) {
      debugPrint("❌ Error renovando token: $e");
    }
    return null;
  }

  Future<void> logout() async {
    _userName = null;
    _token = null;
    _connectionStatus = UserConnectionStatus.offline;
    await _clearUserFromPrefs();

    // --- MEJORA: Detener el servicio en segundo plano ---
    final service = FlutterBackgroundService();
    if (await service.isRunning()) {
      service.invoke('stopService');
    }

    notifyListeners();
  }

  Future<String?> getToken() async {
    // Si el token no está en memoria, intenta cargarlo desde prefs.
    _token ??= _prefs.getString('token');
    return _token;
  }

  Future<void> saveToken(String token) async {
    _token = token;
    await _prefs.setString('token', token);
  }

  // Métodos internos para guardar/cargar en SharedPreferences
  Future<void> _saveUserToPrefs() async {
    if (_userName != null) {
      await _prefs.setString('auth_user_name', _userName!);
      // Guardamos el enum como un String
      await _prefs.setString('auth_user_status', _connectionStatus.name);
    }
  }

  void _loadUserFromPrefs() {
    final savedRemember = _prefs.getBool('recordarme') ?? false;
    if (savedRemember) {
      _userName = _prefs.getString('auth_user_name');
      _token = _prefs.getString('token');
      if (_userName != null && _token != null) {
        final statusString = _prefs.getString('auth_user_status');
        _connectionStatus = UserConnectionStatus.values.firstWhere(
          (e) => e.name == statusString,
          orElse: () => UserConnectionStatus.online,
        );
      } else {
        // Si no hay usuario o token, reseteamos
        _userName = null;
        _token = null;
        _connectionStatus = UserConnectionStatus.offline;
      }
    } else {
      _connectionStatus = UserConnectionStatus.offline;
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> _clearUserFromPrefs() async {
    await _prefs.remove('auth_user_name');
    await _prefs.remove('auth_user_status');
    await _prefs.remove('token');
    await _prefs.remove('saved_username');
    await _prefs.remove('saved_password');
  }
}

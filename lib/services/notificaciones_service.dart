import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart'; // 👈 Import para comprobar conexión
import 'package:mediapp/services/vibracion_service.dart'; // Importar servicio de vibración

class NotificacionesService {
  static final NotificacionesService _instance = NotificacionesService._internal();
  factory NotificacionesService() => _instance;
  NotificacionesService._internal();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool? _estaEnLinea;

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    const AndroidInitializationSettings androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initSettings = InitializationSettings(android: androidInit);

    await _crearCanalesNotificacion(); // <-- AÑADIDO: Crear canales al iniciar

    await _plugin.initialize(initSettings);
    _initialized = true;
    iniciarMonitoreoConexion(); // Inicia el monitoreo al inicializar el servicio
  }

  Future<void> solicitarPermisoNotificaciones() async {
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }
  }

  /// Crea todos los canales de notificación necesarios para la app.
  Future<void> _crearCanalesNotificacion() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'mediapp_tracking_channel', // ID del canal para el servicio en segundo plano
        'Seguimiento de Ubicación', // Nombre visible para el usuario
        description: 'Notificación para el seguimiento de ubicación en segundo plano.',
        importance:
            Importance.defaultImportance, // Usar una importancia adecuada para foreground services
        playSound: false,
        showBadge: false,
        enableVibration: false);

    // +++ NUEVO: Canal para alertas de emergencia (con sonido y alta prioridad)
    const AndroidNotificationChannel emergencyChannel = AndroidNotificationChannel(
      'mediapp_emergency_channel',
      'Alertas de Emergencia',
      description: 'Notificaciones críticas de emergencia.',
      importance: Importance.max,
      playSound: true,
    );

    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(emergencyChannel);

    debugPrint("Canal de notificación 'mediapp_tracking_channel' creado.");
  }

  /// Inicia el monitoreo de la conexión a internet.
  void iniciarMonitoreoConexion() async {
    if (_connectivitySubscription != null) return; // Ya está monitoreando

    // Obtener estado inicial para no notificar al arrancar la app
    final connectivityResult = await Connectivity().checkConnectivity();
    _estaEnLinea = !connectivityResult.contains(ConnectivityResult.none);

    // Escuchar cambios
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((results) {
      final bool ahoraEstaEnLinea = !results.contains(ConnectivityResult.none);

      // Solo notificar si el estado realmente cambió
      if (_estaEnLinea != ahoraEstaEnLinea) {
        if (ahoraEstaEnLinea) {
          _mostrarNotificacionConectado();
        } else {
          _mostrarNotificacionDesconectado();
        }
        _estaEnLinea = ahoraEstaEnLinea; // Actualizar el estado
      }
    });
  }

  /// Muestra una notificación cuando se recupera la conexión.
  Future<void> _mostrarNotificacionConectado() async {
    if (!await getNotificacionesActivas()) return;
    _vibrarSiActivo(); // Añadir vibración

    const androidDetails = AndroidNotificationDetails(
      'conexion_recuperada_id',
      'Conexión Recuperada',
      channelDescription: 'Notificación para cuando vuelve el internet.',
      importance: Importance.low,
      priority: Priority.low,
    );
    const notificationDetails = NotificationDetails(android: androidDetails);
    await _plugin.show(
        1, 'Conexión recuperada', 'Ahora cuentas con señal de internet.', notificationDetails);
  }

  /// Muestra una notificación cuando se pierde la conexión.
  Future<void> _mostrarNotificacionDesconectado() async {
    if (!await getNotificacionesActivas()) return;
    _vibrarSiActivo(); // Añadir vibración

    const androidDetails = AndroidNotificationDetails(
      'conexion_perdida_id',
      'Conexión Perdida',
      channelDescription: 'Notificación para cuando se pierde el internet.',
      importance: Importance.low,
      priority: Priority.low,
    );
    const notificationDetails = NotificationDetails(android: androidDetails);
    await _plugin.show(
        2, 'Conexión perdida', 'Ahora no cuentas con señal de internet.', notificationDetails);
  }

  /// Guarda el estado del switch (llamado desde tu SettingsPage)
  Future<void> setNotificacionesActivas(bool isEnabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notificationsEnabled', isEnabled);
  }

  /// Lee el estado del switch
  Future<bool> getNotificacionesActivas() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('notificationsEnabled') ?? true;
  }

  /// 🔹 Mostrar notificación solo si están activas **y hay conexión**
  Future<void> mostrarNotificacionFormularioEnviado() async {
    if (!_initialized) return;

    final bool activas = await getNotificacionesActivas();
    if (!activas) return;

    // ✅ Verificar conexión a Internet antes de notificar
    final connectivityResult = await Connectivity().checkConnectivity();
    final bool estaEnLinea = !connectivityResult.contains(ConnectivityResult.none);

    if (!estaEnLinea) {
      // Si no hay conexión, no mostrar la notificación
      if (kDebugMode) {
        debugPrint('No hay conexión: no se muestra la notificación.');
      }
      return;
    }

    _vibrarSiActivo(); // Añadir vibración

    // ✅ Si está en línea, mostrar notificación
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'formulario_enviado_id', 'Formulario Enviado',
        channelDescription: 'Notificación cuando se envía el formulario',
        importance: Importance.max,
        priority: Priority.high);

    const NotificationDetails notificationDetails = NotificationDetails(android: androidDetails);

    await _plugin.show(
      0,
      'Formulario enviado correctamente',
      '¡El registro del medidor fue enviado con éxito!',
      notificationDetails,
    );
  }

  /// Muestra una notificación de emergencia con alta prioridad
  Future<void> mostrarNotificacionEmergencia(String titulo, String cuerpo) async {
    if (!_initialized) return;

    _vibrarSiActivo();

    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'mediapp_emergency_channel',
      'Alertas de Emergencia',
      channelDescription: 'Notificaciones críticas de emergencia.',
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: true, // Intenta mostrarse sobre otras apps
    );

    const NotificationDetails notificationDetails = NotificationDetails(android: androidDetails);
    await _plugin.show(999, titulo, cuerpo, notificationDetails);
  }

  /// Método auxiliar para vibrar si la opción está activada en SharedPreferences.
  Future<void> _vibrarSiActivo() async {
    final prefs = await SharedPreferences.getInstance();
    // Usamos 'vibrationEnabled' que es la clave guardada en settings_pages.dart
    if (prefs.getBool('vibrationEnabled') ?? false) {
      VibrationService.vibrate(duration: 50);
    }
  }

  void dispose() {
    _connectivitySubscription?.cancel();
  }
}

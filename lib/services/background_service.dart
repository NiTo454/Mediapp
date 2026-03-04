// lib/services/background_service.dart
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_background_service_android/flutter_background_service_android.dart';
import 'package:geolocator/geolocator.dart';
// Importar Geolocator
import 'package:mediapp/di/dependencia_injection.dart'; // Importar el archivo de inyección de dependencias
import 'package:mediapp/services/auth_service.dart';
import 'package:mediapp/services/location_sync_service.dart';

// Fallback DI initializer: define configureDependencies here so the background
// service can call it; replace the body to call your real DI setup if needed.
Future<void> configureDependencies() async {
  // This is the REAL dependency injection setup.
  await DependencyInjection.setup();
}

// 1. Esta función se ejecuta cuando se inicializa el servicio
@pragma('vm:entry-point')
Future<void> onStart(ServiceInstance service) async {
  // Permite que el servicio se ejecute en un Isolate separado
  DartPluginRegistrant.ensureInitialized();

  // Inyectamos nuestras dependencias
  await configureDependencies();
  final locationSyncService = getIt<LocationSyncService>();
  final authService = getIt<AuthService>();

  // Si el servicio es una instancia de Android, lo configuramos como foreground
  if (service is AndroidServiceInstance) {
    service.on('setAsForeground').listen((event) {
      service.setAsForegroundService();
    });

    service.on('setAsBackground').listen((event) {
      service.setAsBackgroundService();
    });
  }

  service.on('stopService').listen((event) {
    service.stopSelf();
  });

  // Conectar al WebSocket tan pronto como el servicio inicie
  final token = await authService.getToken();
  if (token != null) {
    locationSyncService.connect(token);
  }

  // Iniciar el stream de ubicación
  Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: 10, // Actualizar cada 10 metros
    ),
  ).listen((Position position) {
    // Enviar la ubicación a través del WebSocket
    locationSyncService.sendLocation(position);
    debugPrint('📍 BG Service: Ubicación enviada ${position.latitude}, ${position.longitude}');
  });
}

// 2. Función para inicializar el servicio
Future<void> initializeBackgroundService() async {
  final service = FlutterBackgroundService();

  // Configuración para Android
  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      isForegroundMode: true,
      autoStart: true,
      notificationChannelId: 'mediapp_tracking_channel',
      initialNotificationTitle: 'MediApp Seguimiento',
      initialNotificationContent: 'El seguimiento de ubicación está activo.',
      foregroundServiceNotificationId: 888,
      foregroundServiceTypes: [AndroidForegroundType.location],
    ),
    // Configuración para iOS (requiere configuración adicional en Xcode)
    iosConfiguration: IosConfiguration(
      autoStart: true,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );
}

// 3. Callback específico para iOS en background
@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  debugPrint('iOS background service callback');
  return true;
}

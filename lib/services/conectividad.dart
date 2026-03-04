import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

class Conectividad {
  // Devuelve un color según el estado de conectividad
  Color getStatusColor(ConnectivityResult result) {
    switch (result) {
      case ConnectivityResult.mobile:
        return const Color(0xFF2196F3); // Azul
      case ConnectivityResult.wifi:
        return const Color(0xFF4CAF50); // Verde
      case ConnectivityResult.none:
        return const Color(0xFFF44336); // Rojo
      default:
        return const Color(0xFF9E9E9E); // Gris
    }
  }

  // Devuelve un mensaje según el estado de conectividad
  String getStatusMessage(ConnectivityResult result) {
    switch (result) {
      case ConnectivityResult.mobile:
        return 'Conectado a datos móviles';
      case ConnectivityResult.wifi:
        return 'Conectado a Wi-Fi';
      case ConnectivityResult.none:
        return 'Sin conexión a internet';
      default:
        return 'Estado desconocido';
    }
  }

  final Connectivity _connectivity = Connectivity();

  // Stream para cambios de conectividad
  Stream<ConnectivityResult> get onConnectivityChanged =>
      _connectivity.onConnectivityChanged.map((list) => list.first);

  // Verifica si hay conexión
  bool isConnected(ConnectivityResult result) {
    return result == ConnectivityResult.mobile ||
        result == ConnectivityResult.wifi;
  }

  // Estado actual de la conectividad
  Future<ConnectivityResult> getCurrentStatus() async {
    final list = await _connectivity.checkConnectivity();
    return list.first;
  }
}

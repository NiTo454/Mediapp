import 'package:flutter/services.dart'; // Para HapticFeedback
import 'package:vibration/vibration.dart';

class VibrationService {
  // Verificar si hay vibrador
  static Future<bool> hasVibrator() async {
    return await Vibration.hasVibrator() ?? false;
  }

  // Vibrar con duración opcional
  static Future<void> vibrate({int duration = 100}) async {
    if (await hasVibrator()) {
      Vibration.vibrate(duration: 500, amplitude: 128); //
    } else {
      // Si no hay vibrador, usamos HapticFeedback de Flutter
      HapticFeedback.lightImpact();
    }
  }

  // Vibración corta de feedback
  static void hapticFeedback() {
    HapticFeedback.heavyImpact();
  }
}

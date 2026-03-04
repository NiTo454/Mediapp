// services/biometric_service.dart
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../modelos/modelo_biometrico.dart';

class BiometricService {
  final LocalAuthentication _auth = LocalAuthentication();
  final SharedPreferences _prefs;

  BiometricService(this._prefs);

  Future<BiometricAvailability> checkAvailability() async {
    try {
      final canCheckBiometrics = await _auth.canCheckBiometrics;
      final isDeviceSupported = await _auth.isDeviceSupported();
      final availableBiometrics = await _auth.getAvailableBiometrics();

      return BiometricAvailability(
        canCheck: canCheckBiometrics,
        isSupported: isDeviceSupported,
        availableTypes: availableBiometrics,
        isAvailable: canCheckBiometrics &&
            isDeviceSupported &&
            availableBiometrics.isNotEmpty,
      );
    } catch (e) {
      return BiometricAvailability.error('Error verificando biometría: $e');
    }
  }

  Future<bool> authenticate({required String localizedReason}) async {
    try {
      return await _auth.authenticate(
        localizedReason: localizedReason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
    } catch (e) {
      throw BiometricAuthException('Error en autenticación: $e');
    }
  }

  Future<bool> getBiometricEnabled() async {
    return _prefs.getBool('biometric_enabled') ?? true;
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _prefs.setBool('biometric_enabled', enabled);
  }

  Future<void> resetBiometricSetting() async {
    await _prefs.setBool('biometric_enabled', true);
  }

  Future<bool> isBiometricsAvailable() async {
    return (await checkAvailability()).isAvailable;
  }
}

/// Excepción personalizada para errores de autenticación biométrica.
class BiometricAuthException implements Exception {
  final String message;
  BiometricAuthException(this.message);
}

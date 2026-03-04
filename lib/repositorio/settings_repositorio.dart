import 'package:mediapp/ui/theme/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mediapp/services/notificaciones_service.dart';
import 'package:mediapp/services/biometria_servicio.dart';

class SettingsRepository {
  final SharedPreferences _prefs;
  final BiometricService _biometricService;

  SettingsRepository(this._prefs, this._biometricService);

  // Tema
  Future<bool> getDarkModeEnabled() async {
    return _prefs.getBool(ThemeProvider.themePrefKey) ?? false;
  }

  Future<void> setDarkModeEnabled(bool enabled) async {
    await _prefs.setBool(ThemeProvider.themePrefKey, enabled);
  }

  /// Restablece todas las configuraciones a sus valores predeterminados.
  Future<void> resetAllSettings() async {
    // Delega el reseteo a los servicios correspondientes
    await _biometricService.setBiometricEnabled(true); // Valor por defecto
    await NotificacionesService().setNotificacionesActivas(true);
    await setDarkModeEnabled(false);
    // Agregar más configuraciones según sea necesario
  }

  Future<Map<String, dynamic>> getAllSettings() async {
    return {
      // Delega la obtención de valores a los servicios correspondientes
      'biometric_enabled': await _biometricService.getBiometricEnabled(),
      'dark_mode_enabled': await getDarkModeEnabled(),
      'notifications_enabled':
          await NotificacionesService().getNotificacionesActivas(),
    };
  }
}

// di/dependency_injection.dart
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../services/conectividad.dart';
import '../services/biometria_servicio.dart';
import '../repositorio/settings_repositorio.dart';
import '../services/notificaciones_service.dart';
import '../ui/providers/cortes_form_provider.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import '../services/location_sync_service.dart'; // 1. Importar el nuevo servicio

// Nota: Los servicios con estado o dependencias se registran aquí.
// Los que son puramente estáticos (como RegistroLocalService) no necesitan registro.

final getIt = GetIt.instance;

class DependencyInjection {
  static Future<void> setup() async {
    // Servicios base
    final sharedPreferences = await SharedPreferences.getInstance();
    getIt.registerSingleton<SharedPreferences>(sharedPreferences);

    // Servicios de infraestructura que sí mantienen un estado o configuración.
    getIt.registerLazySingleton<Connectivity>(() => Connectivity());
    getIt.registerSingleton<Conectividad>(
      Conectividad(),
    );

    // Servicios de aplicación
    getIt.registerSingleton<BiometricService>(
      BiometricService(getIt<SharedPreferences>()),
    );

    // AuthService depende de SharedPreferences y Connectivity
    getIt.registerSingleton<AuthService>(
      AuthService(getIt<SharedPreferences>(), getIt<Connectivity>()),
    );

    // ServicioApi depende de AuthService
    getIt.registerLazySingleton<ServicioApi>(
        () => ServicioApi(getIt<AuthService>()));

    // 2. Registrar el servicio de sincronización de ubicación
    getIt.registerLazySingleton<LocationSyncService>(() => LocationSyncService());

    getIt.registerSingleton<NotificacionesService>(NotificacionesService());

    // Providers: CortesFormProvider is managed by ChangeNotifierProvider in the widget tree,
    // so it should create a new instance each time and not be registered as a singleton here.

    // Repositorios
    getIt.registerSingleton<SettingsRepository>(
      SettingsRepository(
        getIt<SharedPreferences>(),
        getIt<BiometricService>(),
      ),
    );
  }

  static void dispose() {
    // Limpia todos los singletons registrados.
    getIt.reset();
  }
}

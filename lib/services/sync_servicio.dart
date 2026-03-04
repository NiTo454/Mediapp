import 'package:mediapp/services/api_service.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/modelos/sync_modelo.dart';

///
/// Servicio refactorizado para orquestar la sincronización de registros pendientes.
/// Delega la lógica compleja a [ServicioApi], actuando como un intermediario simple.
///
class SyncServicio {

  ///
  /// Ejecuta el proceso de sincronización principal.
  /// Llama al método centralizado en [ServicioApi] que maneja todos los tipos de registros.
  ///
  static Future<SyncResult> syncPendingRecords() async {
    final apiService = getIt<ServicioApi>(); // Obtener la instancia
    // Llama al método de sincronización maestro que ya existe en el API Service.
    final Map<String, dynamic> resultadoApi = await apiService.sincronizarRegistrosPendientes(); // Usar la instancia

    // Si la API indica que no había conexión, devolvemos un resultado vacío.
    if (resultadoApi['success'] == false && resultadoApi['message'] == 'Sin conexión a internet') {
      return SyncResult.empty();
    }

    // Procesa la respuesta de la API para adaptarla al modelo SyncResult.
    final enviados = resultadoApi.entries
        .where((e) => e.key.endsWith('_enviados'))
        .fold<int>(0, (prev, e) => prev + (e.value as int));

    final errores = resultadoApi['errores'] as int? ?? 0;

    // Nota: La API actual no devuelve los detalles de cada error, solo el conteo.
    // Por lo tanto, la lista de errores detallados estará vacía.
    return SyncResult(
      total: enviados + errores,
      successful: enviados,
      failed: errores,
      errors: [], // La API no provee detalles de errores individuales.
    );
  }

  ///
  /// Obtiene el conteo total de todos los registros pendientes de sincronización.
  ///
  static Future<int> getPendingCount() async {
    final apiService = getIt<ServicioApi>(); // Obtener la instancia
    final conteos = await apiService.obtenerConteoPendientes(); // Usar la instancia
    // Suma todos los valores del mapa de conteos.
    return conteos.values.fold<int>(0, (sum, count) => sum + count);
  }
}
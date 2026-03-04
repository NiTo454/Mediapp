import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http_parser/http_parser.dart'
    show MediaType; // ignore: depend_on_referenced_packages
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mediapp/services/registro_local_service.dart';
import 'package:mediapp/services/auth_service.dart';
import 'package:mediapp/modelos/corte_data.dart';
import 'package:mediapp/modelos/entrega_individual_data.dart';
import 'package:mediapp/modelos/entrega_edificio_data.dart';
import 'package:mediapp/modelos/medidor_data.dart';
import 'package:mediapp/modelos/infraestructura_data.dart';
import 'package:mediapp/modelos/notificacion_data.dart';
import 'package:mediapp/services/api_exceptions.dart';

class HistoricalPoint {
  final LatLng point;
  final DateTime timestamp;

  HistoricalPoint({required this.point, required this.timestamp});
}

class ServicioApi {
  final String urlBase = 'https://mediapi.caamthapp.online/api';

  static const String _authPath = '/auth';
  static const String _cortesPath = '/cortes';
  static const String _entregasPath = '/entregas';
  static const String _medidoresPath = '/medidores';
  static const String _infraestructuraPath = '/infraestructura';
  static const String _notificadoresPath = '/notificadores';
  static const String _reportesPath = '/reportes';
  static const String _configuracionPath = '/configuracion';
  static const String _healthPath = '/health';

  final AuthService _authService;

  ServicioApi(this._authService);

  /// Verificar conectividad
  Future<bool> tieneConexion() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    return !connectivityResult.contains(ConnectivityResult.none);
  }

  /// =============================================
  /// MÉTODOS DE SINCRONIZACIÓN OFFLINE
  /// =============================================

  /// Guardar entrega individual pendiente
  Future<void> guardarEntregaIndividualPendiente(Map<String, dynamic> entrega) =>
      RegistroLocalService.guardarEntregaIndividual(entrega);

  /// Guardar entrega edificio pendiente
  Future<void> guardarEntregaEdificioPendiente(Map<String, dynamic> entrega) =>
      RegistroLocalService.guardarEntregaEdificio(entrega);

  /// Guardar corte de servicio pendiente
  Future<void> guardarCortePendiente(Map<String, dynamic> corte) =>
      RegistroLocalService.guardarCorte(corte);

  /// Guardar medidor pendiente
  Future<void> guardarMedidorPendiente(Map<String, dynamic> medidor) =>
      RegistroLocalService.guardarMedidor(medidor);

  /// Guardar infraestructura pendiente
  Future<void> guardarInfraestructuraPendiente(Map<String, dynamic> infra) =>
      RegistroLocalService.guardarInfraestructura(infra);

  /// Guardar notificación pendiente
  Future<void> guardarNotificacionPendiente(Map<String, dynamic> notificacion) =>
      RegistroLocalService.guardarNotificacion(notificacion);

  /// Obtener conteo de registros pendientes
  Future<Map<String, int>> obtenerConteoPendientes() =>
      RegistroLocalService.obtenerConteoTotalPendientes();

  /// --- MEJORA: Función genérica para sincronizar una cola de pendientes ---
  Future<void> _sincronizarCola(
      {required Future<List<Map<String, dynamic>>> Function() funcionObtener,
      required Future<void> Function(int) funcionEliminar,
      required Future<Map<String, dynamic>> Function(Map<String, dynamic>) funcionEnvio,
      required Map<String, dynamic> resultados,
      required String contadorExito,
      required String? token}) async {
    final pendientes = await funcionObtener();

    for (final item in pendientes) {
      try {
        final data = item['datos'] as Map<String, dynamic>;
        data['token'] = token;
        await funcionEnvio(data);
        resultados[contadorExito] = (resultados[contadorExito] as int) + 1;
        // Eliminar el registro exitoso de la BD
        await funcionEliminar(item['id'] as int);
      } catch (e) {
        resultados['errores'] = (resultados['errores'] as int) + 1;
        if (kDebugMode) {
          debugPrint('❌ Error sincronizando item: $e');
        }
      }
    }
  }

  /// Sincronizar todos los registros pendientes
  Future<Map<String, dynamic>> sincronizarRegistrosPendientes() async {
    if (!await tieneConexion()) {
      return {'success': false, 'message': 'Sin conexión a internet'};
    }

    final currentToken = await _authService.getToken();

    final resultados = <String, dynamic>{
      'cortes_enviados': 0,
      'entregas_individuales_enviadas': 0,
      'entregas_edificio_enviadas': 0,
      'medidores_enviados': 0,
      'infraestructuras_enviadas': 0,
      'notificaciones_enviadas': 0,
      'errores': 0,
      'success': false,
      'message': '',
    };

    // --- MEJORA: Desestructuración para evitar repetición de código ---
    // Se define una lista de tareas de sincronización.
    final tareasSincronizacion = [
      (
        funcionObtener: RegistroLocalService.obtenerCortes,
        funcionEliminar: RegistroLocalService.eliminarCorte,
        funcionEnvio: _enviarCorteServicio,
        contadorExito: 'cortes_enviados'
      ),
      (
        funcionObtener: RegistroLocalService.obtenerEntregasIndividuales,
        funcionEliminar: RegistroLocalService.eliminarEntregaIndividual,
        funcionEnvio: _enviarEntregaIndividual,
        contadorExito: 'entregas_individuales_enviadas'
      ),
      (
        funcionObtener: RegistroLocalService.obtenerEntregasEdificio,
        funcionEliminar: RegistroLocalService.eliminarEntregaEdificio,
        funcionEnvio: _enviarEntregaEdificio,
        contadorExito: 'entregas_edificio_enviadas'
      ),
      (
        funcionObtener: RegistroLocalService.obtenerMedidores,
        funcionEliminar: RegistroLocalService.eliminarMedidor,
        funcionEnvio: _enviarMedidor,
        contadorExito: 'medidores_enviados'
      ),
      (
        funcionObtener: RegistroLocalService.obtenerInfraestructuras,
        funcionEliminar: RegistroLocalService.eliminarInfraestructura,
        funcionEnvio: _enviarInfraestructura,
        contadorExito: 'infraestructuras_enviadas'
      ),
      (
        funcionObtener: RegistroLocalService.obtenerNotificaciones,
        funcionEliminar: RegistroLocalService.eliminarNotificacion,
        funcionEnvio: _enviarNotificacion,
        contadorExito: 'notificaciones_enviadas'
      ),
    ];

    try {
      // Se itera sobre la lista de tareas y se ejecuta la sincronización para cada una.
      for (final tarea in tareasSincronizacion) {
        await _sincronizarCola(
          funcionObtener: tarea.funcionObtener,
          funcionEliminar: tarea.funcionEliminar,
          funcionEnvio: tarea.funcionEnvio,
          resultados: resultados,
          contadorExito: tarea.contadorExito,
          token: currentToken,
        );
      }

      final totalEnviados = resultados.entries
          .where((e) => e.key.endsWith('_enviados'))
          .fold<int>(0, (prev, e) => prev + (e.value as int));

      final totalErrores = resultados['errores'] as int;

      if (totalEnviados == 0 && totalErrores == 0) {
        resultados['message'] = 'No había registros pendientes para sincronizar.';
      } else {
        resultados['message'] = 'Sincronización completada.';
      }
      resultados['success'] = true;

      if (kDebugMode) {
        debugPrint('✅ Sincronización completada: $resultados');
      }
    } catch (e) {
      resultados['success'] = false;
      resultados['message'] = 'Error general en sincronización: $e';
      if (kDebugMode) {
        debugPrint('❌ Error general en sincronización: $e');
      }
    }

    return resultados;
  }

  /// =============================================
  /// MÉTODOS PRINCIPALES CON SOPORTE OFFLINE
  /// =============================================

  /// Registrar corte de servicio (online/offline)
  Future<Map<String, dynamic>> registrarCorteServicio({
    required CorteData corteData,
  }) async {
    // Convertir el modelo a un mapa para compatibilidad con RegistroLocalService
    final Map<String, dynamic> corteDataMap = corteData.toJson();

    return _ejecutarConSoporteOffline(
      onlineAction: () => _enviarCorteServicio(corteDataMap),
      offlineAction: () => guardarCortePendiente(corteDataMap),
    );
  }

  /// Registrar entrega individual (online/offline)
  Future<Map<String, dynamic>> registrarEntregaIndividual({
    required EntregaIndividualData entregaData,
  }) async {
    final Map<String, dynamic> entregaDataMap = entregaData.toJson();
    return _ejecutarConSoporteOffline(
      onlineAction: () => _enviarEntregaIndividual(entregaDataMap),
      offlineAction: () => guardarEntregaIndividualPendiente(entregaDataMap),
    );
  }

  /// Registrar entrega en edificio (online/offline)
  Future<Map<String, dynamic>> registrarEntregaEdificio({
    required EntregaEdificioData entregaEdificioData,
  }) async {
    final Map<String, dynamic> entregaDataMap = entregaEdificioData.toJson();
    return _ejecutarConSoporteOffline(
      onlineAction: () => _enviarEntregaEdificio(entregaDataMap),
      offlineAction: () => guardarEntregaEdificioPendiente(entregaDataMap),
    );
  }

  /// Registrar medidor (online/offline)
  Future<Map<String, dynamic>> registrarMedidor({
    required MedidorData medidorData,
  }) async {
    final Map<String, dynamic> medidorDataMap = medidorData.toJson();
    return _ejecutarConSoporteOffline(
      onlineAction: () => _enviarMedidor(medidorDataMap),
      offlineAction: () => guardarMedidorPendiente(medidorDataMap),
    );
  }

  /// Registrar infraestructura (online/offline)
  Future<Map<String, dynamic>> registrarInfraestructura({
    required InfraestructuraData infraestructuraData,
  }) async {
    final Map<String, dynamic> infraDataMap = infraestructuraData.toJson();
    return _ejecutarConSoporteOffline(
      onlineAction: () => _enviarInfraestructura(infraDataMap),
      offlineAction: () => guardarInfraestructuraPendiente(infraDataMap),
    );
  }

  /// Registrar notificación de adeudo (online/offline)
  Future<Map<String, dynamic>> registrarNotificacion({
    required NotificacionData notificacionData,
  }) async {
    final Map<String, dynamic> notificacionDataMap = notificacionData.toJson();
    return _ejecutarConSoporteOffline(
      onlineAction: () => _enviarNotificacion(notificacionDataMap),
      offlineAction: () => guardarNotificacionPendiente(notificacionDataMap),
    );
  }

  /// =============================================
  /// MÉTODOS PRIVADOS PARA ENVÍO ONLINE
  /// =============================================

  /// --- MEJORA: Método genérico para manejar la lógica online/offline ---
  Future<Map<String, dynamic>> _ejecutarConSoporteOffline({
    required Future<Map<String, dynamic>> Function() onlineAction,
    required Future<void> Function() offlineAction,
  }) async {
    if (await tieneConexion()) {
      try {
        return await onlineAction();
      } on TimeoutException {
        await offlineAction();
        return {'local': true, 'message': 'Guardado localmente por timeout de red'};
      } catch (e) {
        // Para otros errores de red o servidor, también guardamos localmente.
        await offlineAction();
        return {'local': true, 'message': 'Guardado localmente por error de conexión'};
      }
    } else {
      // Si no hay conexión, guardamos directamente.
      await offlineAction();
      return {'local': true, 'message': 'Guardado localmente (sin conexión)'};
    }
  }

  /// --- CORRECCIÓN: Reescribir para usar MultipartRequest y enviar archivos ---
  Future<Map<String, dynamic>> _enviarCorteServicio(Map<String, dynamic> data) async {
    return _enviarPeticionMultipart(
      ruta: '$_cortesPath/cortes-servicio',
      token: data['token'] as String?,
      campos: {
        'numero_cuenta': data['numero_cuenta'] as String,
        'numero_medidor': data['numero_medidor'] as String,
        'suspension_agua': (data['suspension_agua'] == true).toString(),
        'suspension_drenaje': (data['suspension_drenaje'] == true).toString(),
        'latitud': data['latitud'].toString(),
        'longitud': data['longitud'].toString(),
        'precision_gps': data['precision_gps']?.toString() ?? '0.0',
      },
      archivos: {
        if (data['foto_procedimiento_path'] != null)
          'foto_procedimiento_path': data['foto_procedimiento_path'] as String,
        if (data['foto_cierre_path'] != null)
          'foto_cierre_path': data['foto_cierre_path'] as String,
      },
    );
  }

  /// Enviar entrega individual al servidor
  Future<Map<String, dynamic>> _enviarEntregaIndividual(Map<String, dynamic> data) async {
    return _enviarPeticionMultipart(
      ruta: '$_entregasPath/entregas-individuales',
      token: data['token'] as String?,
      campos: {
        'cuenta': data['cuenta'] as String,
        'latitud': data['latitud'].toString(),
        'longitud': data['longitud'].toString(),
        'precision_gps': data['precision_gps'].toString(),
      },
      archivos: {
        if (data['foto_path'] != null) 'foto': data['foto_path'] as String,
      },
    );
  }

  /// Enviar entrega edificio al servidor
  Future<Map<String, dynamic>> _enviarEntregaEdificio(Map<String, dynamic> data) async {
    return _enviarPeticionMultipart(
      ruta: '$_entregasPath/entregas-edificio',
      token: data['token'] as String?,
      campos: {
        'cuentas': data['cuentas'] as String, // El backend espera 'cuentas'
        'latitud': data['latitud'].toString(),
        'longitud': data['longitud'].toString(),
        'precision_gps': data['precision_gps'].toString(),
      },
      archivos: {
        if (data['foto_path'] != null) 'foto': data['foto_path'] as String,
      },
    );
  }

  /// Enviar medidor al servidor
  Future<Map<String, dynamic>> _enviarMedidor(Map<String, dynamic> data) async {
    return _enviarPeticionMultipart(
      ruta: '$_medidoresPath/medidores',
      token: data['token'] as String?,
      campos: {
        'cuenta': data['cuenta'] as String,
        'medidor': data['medidor'] as String,
        'lectura': data['lectura'] as String,
        'latitud': data['latitud'].toString(),
        'longitud': data['longitud'].toString(),
      },
      archivos: {
        if (data['foto_fachada_path'] != null) 'foto_fachada': data['foto_fachada_path'] as String,
      },
    );
  }

  /// Enviar infraestructura al servidor
  Future<Map<String, dynamic>> _enviarInfraestructura(Map<String, dynamic> data) async {
    return _enviarPeticionMultipart(
      ruta: '$_infraestructuraPath/infraestructura',
      token: data['token'] as String?,
      campos: {
        'descripcion': data['descripcion'] as String,
        'latitud': data['latitud'].toString(),
        'longitud': data['longitud'].toString(),
      },
      archivos: {
        if (data['foto_factura_path'] != null) 'foto_factura': data['foto_factura_path'] as String,
        if (data['ruta_audio_path'] != null) 'audio': data['ruta_audio_path'] as String,
      },
      listasDeArchivos: {
        'fotos_trabajo': List<String>.from(data['fotos_trabajo'] as List),
      },
    );
  }

  /// Enviar notificación al servidor
  Future<Map<String, dynamic>> _enviarNotificacion(Map<String, dynamic> data) async {
    return _enviarPeticionMultipart(
      ruta: _notificadoresPath, // El endpoint es /api/notificadores
      token: data['token'] as String?,
      campos: {
        'observaciones': data['observaciones'] as String,
        'latitud': data['latitud'].toString(),
        'longitud': data['longitud'].toString(),
        'precision_gps': data['precision_gps']?.toString() ?? '0.0',
      },
      archivos: {
        // CORRECCIÓN: El backend espera el archivo con el nombre de campo 'foto', como se probó en Postman.
        if (data['foto_path'] != null) 'foto': data['foto_path'] as String,
      },
    );
  }

  /// =============================================
  /// MÉTODOS EXISTENTES (MANTENIDOS Y MEJORADOS)
  /// =============================================

  /// Inicia sesión (solo online)
  Future<Map<String, dynamic>?> loginUsuario(
    String usuario,
    String password, // CORREGIDO
  ) async {
    if (!await verificarSaludServidor()) {
      throw Exception(
          await tieneConexion() ? 'No se pudo conectar al servidor.' : 'Sin conexión a internet.');
    }

    try {
      final response = await http
          .post(
            Uri.parse('$urlBase$_authPath/login'),
            headers: {
              'Content-Type': 'application/json',
              'ngrok-skip-browser-warning':
                  'true', // <-- AÑADIDO: Para saltar la advertencia de ngrok
            },
            body: jsonEncode({'usuario': usuario, 'password': password}), // CORREGIDO
          )
          .timeout(const Duration(seconds: 15));

      if (kDebugMode) {
        debugPrint('Status login: ${response.statusCode}');
        debugPrint('Body login: ${response.body}');
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        // --- CORRECCIÓN ---
        // En lugar de solo guardar el token, llamamos al método login del AuthService
        // para que actualice el estado completo del usuario.
        // El backend devuelve un objeto 'user' dentro de la respuesta.
        if (data['user'] != null && data['token'] != null) {
          await _authService.login(data);
        }
        return data; // Se devuelve la data completa por si se necesita en la UI.
      } else if (response.statusCode == 401) {
        throw UnauthorizedException();
      } else {
        throw Exception('Error del servidor: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('Error de red. Verifica tu conexión.');
    } on TimeoutException {
      throw Exception('El servidor tardó demasiado en responder.');
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error en loginUsuario: $e');
      }
      rethrow;
    }
  }

  // --- MEJORA: Método centralizado para enviar peticiones multipart ---
  Future<Map<String, dynamic>> _enviarPeticionMultipart({
    required String ruta,
    String? token,
    Map<String, String> campos = const {},
    Map<String, String> archivos = const {},
    Map<String, List<String>> listasDeArchivos = const {},
  }) async {
    try {
      final uri = Uri.parse('$urlBase$ruta');
      final request = http.MultipartRequest('POST', uri);

      request.headers['ngrok-skip-browser-warning'] = 'true';

      // Añadir token
      final effectiveToken = token ?? await _authService.getToken();
      if (effectiveToken != null) {
        request.headers['Authorization'] = 'Bearer $effectiveToken';
      }

      // Añadir campos
      request.fields.addAll(campos);

      // Añadir archivos individuales
      for (final entry in archivos.entries) {
        if (entry.value.isNotEmpty) {
          request.files.add(await http.MultipartFile.fromPath(entry.key, entry.value));
        }
      }

      // Añadir listas de archivos
      for (final entry in listasDeArchivos.entries) {
        for (final path in entry.value) {
          if (path.isNotEmpty) {
            request.files.add(await http.MultipartFile.fromPath(entry.key, path));
          }
        }
      }

      final streamedResponse = await request.send().timeout(const Duration(seconds: 30));

      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw ApiException('Error en la petición', statusCode: response.statusCode);
      }
    } on SocketException {
      throw NetworkException();
    } on TimeoutException {
      throw TimeoutException('La subida del archivo excedió el tiempo límite.');
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error en _enviarPeticionMultipart ($ruta): $e');
      }
      rethrow;
    }
  }

  /// Registrar usuario (solo online)
  Future<bool> registrarUsuario({
    required String nombre,
    required String apellidoPaterno,
    required String apellidoMaterno,
    required int numeroEmpleado,
    required String usuario,
    required String password,
  }) async {
    if (!await tieneConexion()) throw NetworkException();

    try {
      final response = await http
          .post(
            Uri.parse('$urlBase$_authPath/registrar'),
            headers: {
              'Content-Type': 'application/json',
              'ngrok-skip-browser-warning': 'true',
            },
            body: json.encode({
              'nombre': nombre,
              'apellido_paterno': apellidoPaterno,
              'apellido_materno': apellidoMaterno,
              'numero_empleado': numeroEmpleado,
              'usuario': usuario,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (kDebugMode) {
        debugPrint('Status registrarUsuario: ${response.statusCode}');
        debugPrint('Body registrarUsuario: ${response.body}');
      }

      return response.statusCode == 201;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error en registrarUsuario: $e');
      }
      rethrow;
    }
  }

  /// Obtener estadísticas (con fallback offline)
  Future<Map<String, dynamic>> obtenerEstadisticasDashboard([
    String? authToken,
  ]) async {
    if (!await tieneConexion()) return _obtenerEstadisticasLocales();

    try {
      final headers = {
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true',
        'Authorization': 'Bearer ${authToken ?? await _authService.getToken()}',
      };

      final response = await http
          .get(
            Uri.parse('$urlBase$_reportesPath/resumen-actividades'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {...data, 'modo_offline': false};
      } else {
        return await _obtenerEstadisticasLocales();
      }
    } catch (e) {
      return await _obtenerEstadisticasLocales();
    }
  }

  /// Obtener estadísticas locales
  Future<Map<String, dynamic>> _obtenerEstadisticasLocales() async {
    final pendientes = await obtenerConteoPendientes();
    int total = 0;
    pendientes.forEach((key, value) {
      total += value;
    });

    return {
      'total_cortes': pendientes['cortes'] ?? 0,
      'total_entregas_individuales': pendientes['entregas_individuales'] ?? 0,
      'total_entregas_edificio': pendientes['entregas_edificio'] ?? 0,
      'total_medidores': pendientes['medidores'] ?? 0,
      'total_infraestructuras': pendientes['infraestructura'] ?? 0,
      'total_notificaciones': pendientes['notificaciones'] ?? 0,
      'total_pendientes': total,
      'modo_offline': true,
    };
  }

  /// Obtener registros cercanos (solo online)
  Future<List<dynamic>> obtenerRegistrosCercanos({
    required double latitud,
    required double longitud,
    int radio = 1000,
    String? authToken,
  }) async {
    if (!await tieneConexion()) throw NetworkException();

    try {
      final headers = {
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true',
        'Authorization': 'Bearer ${authToken ?? await _authService.getToken()}',
      };

      final response = await http
          .get(
            Uri.parse(
                '$urlBase$_reportesPath/registros-cercanos?latitud=$latitud&longitud=$longitud&radio=$radio'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw ApiException('Error al obtener registros cercanos', statusCode: response.statusCode);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error en obtenerRegistrosCercanos: $e');
      }
      rethrow;
    }
  }

  /// Obtener configuraciones (con cache local)
  Future<Map<String, dynamic>> obtenerConfiguraciones([String? authToken]) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true',
        'Authorization': 'Bearer ${authToken ?? await _authService.getToken()}',
      };

      final response = await http
          .get(
            Uri.parse('$urlBase$_configuracionPath/configuraciones'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cache_configuraciones', json.encode(data));
        return data;
      } else {
        throw ApiException('Error al obtener configuraciones', statusCode: response.statusCode);
      }
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      final cache = prefs.getString('cache_configuraciones');
      if (cache != null) {
        return json.decode(cache);
      }
      return {};
    }
  }

  /// =============================================
  /// MÉTODOS DE CONSULTA DE HISTORIAL
  /// =============================================

  /// Obtener historial de registros enviados por el usuario
  Future<List<Map<String, dynamic>>> obtenerRegistrosEnviados() async {
    if (!await tieneConexion()) throw NetworkException();

    try {
      final headers = {
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true',
        'Authorization': 'Bearer ${await _authService.getToken()}',
      };

      // CORRECCIÓN: El endpoint correcto para el historial del usuario es '/reportes/historial'
      final response = await http
          .get(
            Uri.parse('$urlBase$_reportesPath/historial'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final List<dynamic> historial = json.decode(response.body);
        return historial.cast<Map<String, dynamic>>();
      } else {
        throw ApiException('Error del servidor al obtener historial',
            statusCode: response.statusCode);
      }
    } catch (e) {
      rethrow; // Re-lanza la excepción para que la UI la maneje
    }
  }

  // --- NUEVO MÉTODO PARA OBTENER HISTORIAL DE UBICACIONES ---
  Future<List<HistoricalPoint>> getHistorialUbicaciones(
      DateTime fechaInicio, DateTime fechaFin) async {
    if (!await tieneConexion()) throw NetworkException();
    final formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
    final inicio = formatter.format(fechaInicio);
    final fin = formatter.format(fechaFin);
    try {
      final response = await http.get(
        Uri.parse(
            '$urlBase$_reportesPath/historial-ubicaciones?fecha_inicio=$inicio&fecha_fin=$fin'),
        headers: {
          'Authorization': 'Bearer ${await _authService.getToken()}',
          'ngrok-skip-browser-warning': 'true',
        },
      ).timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((item) {
          return HistoricalPoint(
            point: LatLng(item['latitud'], item['longitud']),
            timestamp: DateTime.parse(item['timestamp']).toLocal(),
          );
        }).toList();
      } else {
        throw ApiException('Error al obtener el historial de ubicaciones',
            statusCode: response.statusCode);
      }
    } catch (e) {
      rethrow;
    }
  }

  // --- NUEVO MÉTODO PARA OBTENER EL CONTEO DE REGISTROS DE UN USUARIO ---
  Future<int> obtenerConteoRegistrosUsuario(String userId) async {
    if (!await tieneConexion()) {
      // Si no hay conexión, no podemos obtener el conteo, devolvemos 0.
      return 0;
    }

    try {
      final headers = {
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true',
        'Authorization': 'Bearer ${await _authService.getToken()}',
      };

      // Asumimos que el backend tiene un endpoint como '/reportes/conteo/{userId}'
      final response = await http
          .get(
            Uri.parse('$urlBase$_reportesPath/conteo/$userId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['conteo'] as int? ?? 0;
      }
      return 0;
    } catch (e) {
      return 0;
    }
  }

  /// Limpiar todos los datos locales
  Future<void> limpiarDatosLocales() async {
    final prefs = await SharedPreferences.getInstance();
    // Limpia los registros pendientes de la base de datos SQLite
    await RegistroLocalService.limpiarTodosLosPendientes();
    await prefs.remove('cache_fallas');
    await prefs.remove('cache_configuraciones');
  }

  /// Verificar salud del servidor
  Future<bool> verificarSaludServidor() async {
    if (!await tieneConexion()) {
      return false;
    }

    try {
      final response = await http.get(Uri.parse('$urlBase$_healthPath'), headers: {
        'ngrok-skip-browser-warning': 'true',
      }).timeout(const Duration(seconds: 5), onTimeout: () {
        return http.Response('Timeout', 408);
      });
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}

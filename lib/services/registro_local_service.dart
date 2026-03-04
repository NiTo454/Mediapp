import 'dart:async';
import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:flutter/foundation.dart';
// ignore: depend_on_referenced_packages
import 'package:path/path.dart';

class RegistroLocalService {
  static Database? _db;

  static Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!; 
  }

  static Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'registros_medidor.db');
    return await openDatabase(
      path,
      version: 4, // Aumentamos la versión de la BD para aplicar los cambios
      onCreate: (db, version) async {
        await _createTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // --- MEJORA: Lógica de migración más robusta ---
        // Se ejecuta para cada versión que falte por aplicar.
        if (oldVersion < 3) {
          // En la v3 se añadió la tabla 'adeudos_pendientes', que ahora está obsoleta.
          // No hacemos nada aquí para evitar crearla.
        }
        if (oldVersion < 4) {
          await db.execute(''' CREATE TABLE IF NOT EXISTS notificaciones_pendientes (id INTEGER PRIMARY KEY AUTOINCREMENT, datos TEXT NOT NULL) ''');
        }
      },
      onDowngrade: (db, oldVersion, newVersion) async {
        // Para desarrollo, si bajas de versión, recrea todo.
        await _createTables(db);
      },
    );
  }

  static Future<void> _createTables(Database db) async {
    // Usamos 'IF NOT EXISTS' para que sea seguro ejecutarlo en onCreate y onUpgrade
    await db.execute('''
      CREATE TABLE IF NOT EXISTS entregas_pendientes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        datos TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS entregas_edificio_pendientes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        datos TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cortes_pendientes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        datos TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS medidores_pendientes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        datos TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS infraestructura_pendiente (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        datos TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notificaciones_pendientes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        datos TEXT NOT NULL
      )
    ''');
  }

  // --- Métodos Genéricos ---

  static Future<void> _guardarPendiente(
      String tabla, Map<String, dynamic> data) async {
    final db = await database;
    await db.insert(tabla, {'datos': json.encode(data)});
    if (kDebugMode) {
      print('🗄️ Registro guardado en tabla: $tabla');
    }
  }

  static Future<List<Map<String, dynamic>>> _obtenerPendientes(
      String tabla) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(tabla);
    return maps.map((map) {
      return {
        'id': map['id'],
        'datos': json.decode(map['datos'] as String),
      };
    }).toList();
  }

  static Future<void> _eliminarPendiente(String tabla, int id) async {
    final db = await database;
    await db.delete(tabla, where: 'id = ?', whereArgs: [id]);
  }

  static Future<int> _contarPendientes(String tabla) async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) FROM $tabla');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  static Future<void> _limpiarTabla(String tabla) async {
    final db = await database;
    await db.delete(tabla);
  }

  // --- Métodos Específicos por Tipo de Registro ---

  // Entregas Individuales
  static Future<void> guardarEntregaIndividual(Map<String, dynamic> data) =>
      _guardarPendiente('entregas_pendientes', data);
  static Future<List<Map<String, dynamic>>> obtenerEntregasIndividuales() =>
      _obtenerPendientes('entregas_pendientes');
  static Future<void> eliminarEntregaIndividual(int id) =>
      _eliminarPendiente('entregas_pendientes', id);
  static Future<int> contarEntregasIndividuales() =>
      _contarPendientes('entregas_pendientes');

  // Entregas Edificio
  static Future<void> guardarEntregaEdificio(Map<String, dynamic> data) =>
      _guardarPendiente('entregas_edificio_pendientes', data);
  static Future<List<Map<String, dynamic>>> obtenerEntregasEdificio() =>
      _obtenerPendientes('entregas_edificio_pendientes');
  static Future<void> eliminarEntregaEdificio(int id) =>
      _eliminarPendiente('entregas_edificio_pendientes', id);
  static Future<int> contarEntregasEdificio() =>
      _contarPendientes('entregas_edificio_pendientes');

  // Cortes
  static Future<void> guardarCorte(Map<String, dynamic> data) =>
      _guardarPendiente('cortes_pendientes', data);
  static Future<List<Map<String, dynamic>>> obtenerCortes() =>
      _obtenerPendientes('cortes_pendientes');
  static Future<void> eliminarCorte(int id) =>
      _eliminarPendiente('cortes_pendientes', id);
  static Future<int> contarCortes() => _contarPendientes('cortes_pendientes');

  // Medidores
  static Future<void> guardarMedidor(Map<String, dynamic> data) =>
      _guardarPendiente('medidores_pendientes', data);
  static Future<List<Map<String, dynamic>>> obtenerMedidores() =>
      _obtenerPendientes('medidores_pendientes');
  static Future<void> eliminarMedidor(int id) =>
      _eliminarPendiente('medidores_pendientes', id);
  static Future<int> contarMedidores() =>
      _contarPendientes('medidores_pendientes');

  // Infraestructura
  static Future<void> guardarInfraestructura(Map<String, dynamic> data) =>
      _guardarPendiente('infraestructura_pendiente', data);
  static Future<List<Map<String, dynamic>>> obtenerInfraestructuras() =>
      _obtenerPendientes('infraestructura_pendiente');
  static Future<void> eliminarInfraestructura(int id) =>
      _eliminarPendiente('infraestructura_pendiente', id);
  static Future<int> contarInfraestructuras() =>
      _contarPendientes('infraestructura_pendiente');

  // Notificaciones (antes Adeudos)
  static Future<void> guardarNotificacion(Map<String, dynamic> data) =>
      _guardarPendiente('notificaciones_pendientes', data);
  static Future<List<Map<String, dynamic>>> obtenerNotificaciones() =>
      _obtenerPendientes('notificaciones_pendientes');
  static Future<void> eliminarNotificacion(int id) =>
      _eliminarPendiente('notificaciones_pendientes', id);
  static Future<int> contarNotificaciones() =>
      _contarPendientes('notificaciones_pendientes');

  // --- Métodos de Gestión General ---

  /// Obtener conteo de todos los registros pendientes
  static Future<Map<String, int>> obtenerConteoTotalPendientes() async {
    return {
      'cortes': await contarCortes(),
      'entregas_individuales': await contarEntregasIndividuales(),
      'entregas_edificio': await contarEntregasEdificio(),
      'medidores': await contarMedidores(),
      'infraestructura': await contarInfraestructuras(),
      'notificaciones': await contarNotificaciones(),
    };
  }

  /// Limpiar todos los datos locales pendientes
  static Future<void> limpiarTodosLosPendientes() async {
    await _limpiarTabla('entregas_pendientes');
    await _limpiarTabla('entregas_edificio_pendientes');
    await _limpiarTabla('cortes_pendientes');
    await _limpiarTabla('medidores_pendientes');
    await _limpiarTabla('infraestructura_pendiente');
    await _limpiarTabla('notificaciones_pendientes');
    if (kDebugMode) {
      print('🧹 Todas las tablas de pendientes han sido limpiadas.');
    }
  }
}

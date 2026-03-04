/// Modelo para representar un registro enviado obtenido desde la API.
class RegistroEnviado {
  final int id;
  final String tipo;
  final DateTime? fechaRegistro;
  final String? numeroCuenta;
  final String? medidor;
  final String? descripcion;
  final Map<String, dynamic> rawData; // Guardamos el mapa original por si acaso

  RegistroEnviado({
    required this.id,
    required this.tipo,
    this.fechaRegistro,
    this.numeroCuenta,
    this.medidor,
    this.descripcion,
    required this.rawData,
  });

  /// Factory constructor para crear una instancia desde un mapa (JSON).
  factory RegistroEnviado.fromMap(Map<String, dynamic> map) {
    // El ID puede ser int o String desde la API, lo normalizamos a int.
    final dynamic idValue = map['id'];
    final int parsedId =
        idValue is int ? idValue : int.tryParse(idValue.toString()) ?? 0;

    return RegistroEnviado(
      id: parsedId,
      tipo: (map['tipo'] as String?)?.toLowerCase() ?? 'desconocido',
      fechaRegistro: DateTime.tryParse(map['fecha_registro'] ?? ''),
      // Usamos 'numero_cuenta' o 'cuenta' dependiendo del tipo de registro.
      numeroCuenta: map['numero_cuenta'] ?? map['cuenta'],
      medidor: map['medidor'],
      descripcion: map['descripcion'],
      rawData: map,
    );
  }

  /// Método para obtener un subtítulo descriptivo.
  String get subtitulo {
    switch (tipo) {
      case 'corte':
      case 'entrega_individual':
        return 'Cuenta: ${numeroCuenta ?? 'N/A'}';
      case 'entrega_edificio':
        return 'Múltiples cuentas';
      case 'medidor':
        return 'Cuenta: ${numeroCuenta ?? 'N/A'} - Medidor: ${medidor ?? 'N/A'}';
      case 'infraestructura':
        return (descripcion ?? 'Sin descripción').length > 40
            ? '${descripcion!.substring(0, 40)}...'
            : (descripcion ?? 'Sin descripción');
      default:
        return 'ID: $id';
    }
  }

  /// Devuelve las entradas del mapa de datos original para mostrar en detalles.
  Iterable<MapEntry<String, dynamic>> get entries => rawData.entries;
}

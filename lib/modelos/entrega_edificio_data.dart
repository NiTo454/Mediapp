import 'dart:convert'; // For json.encode

class EntregaEdificioData {
  final List<String> cuentas;
  final String fotoPath;
  final double latitud;
  final double longitud;
  final double precision;
  final String fechaRegistro;

  EntregaEdificioData({
    required this.cuentas,
    required this.fotoPath,
    required this.latitud,
    required this.longitud,
    required this.precision,
    required this.fechaRegistro,
  });

  Map<String, dynamic> toJson() => {
        'cuentas': json.encode(cuentas), // Backend expects JSON string
        'foto_path': fotoPath,
        'latitud': latitud, 'longitud': longitud, 'precision_gps': precision, 'fecha_registro': fechaRegistro,
      };
}
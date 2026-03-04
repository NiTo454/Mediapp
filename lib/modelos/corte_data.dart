class CorteData {
  final String numeroCuenta;
  final String numeroMedidor;
  final bool suspensionAgua;
  final bool suspensionDrenaje;
  final double latitud;
  final double longitud;
  final double? precisionGps;
  final String? fotoProcedimientoPath;
  final String? fotoCierrePath;
  final String fechaRegistro; // Stored as ISO8601 string

  CorteData({
    required this.numeroCuenta,
    required this.numeroMedidor,
    required this.suspensionAgua,
    required this.suspensionDrenaje,
    required this.latitud,
    required this.longitud,
    this.precisionGps,
    this.fotoProcedimientoPath,
    this.fotoCierrePath,
    required this.fechaRegistro,
  });

  Map<String, dynamic> toJson() => {
        'numero_cuenta': numeroCuenta, 'numero_medidor': numeroMedidor, 'suspension_agua': suspensionAgua, 'suspension_drenaje': suspensionDrenaje, 'latitud': latitud, 'longitud': longitud, 'precision_gps': precisionGps, 'foto_procedimiento_path': fotoProcedimientoPath, 'foto_cierre_path': fotoCierrePath, 'fecha_registro': fechaRegistro,
      };
}
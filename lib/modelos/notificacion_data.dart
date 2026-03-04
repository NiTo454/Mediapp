class NotificacionData {
  final String fotoPath;
  final String observaciones;
  final double latitud;
  final double longitud;
  final double? precisionGps;
  final String fechaRegistro;

  NotificacionData({
    required this.fotoPath,
    required this.observaciones,
    required this.latitud,
    required this.longitud,
    this.precisionGps,
    required this.fechaRegistro,
  });

  Map<String, dynamic> toJson() => {
        'foto_path': fotoPath,
        'observaciones': observaciones,
        'latitud': latitud,
        'longitud': longitud,
        'precision_gps': precisionGps,
        'fecha_registro': fechaRegistro,
      };
}
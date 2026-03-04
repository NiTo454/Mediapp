class EntregaIndividualData {
  final String cuenta;
  final String fotoPath;
  final double latitud;
  final double longitud;
  final double precision;
  final String fechaRegistro;

  EntregaIndividualData({
    required this.cuenta,
    required this.fotoPath,
    required this.latitud,
    required this.longitud,
    required this.precision,
    required this.fechaRegistro,
  });

  Map<String, dynamic> toJson() => {
        'cuenta': cuenta,
        'foto_path': fotoPath,
        'latitud': latitud,
        'longitud': longitud,
        'precision_gps': precision,
        'fecha_registro': fechaRegistro,
      };
}
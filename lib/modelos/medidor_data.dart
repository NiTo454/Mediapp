class MedidorData {
  final String cuenta;
  final String medidor;
  final String lectura;
  final String fotoFachadaPath;
  final double latitud;
  final double longitud;
  final double? precision;
  final String fechaRegistro;

  MedidorData({
    required this.cuenta,
    required this.medidor,
    required this.lectura,
    required this.fotoFachadaPath,
    required this.latitud,
    required this.longitud,
    this.precision,
    required this.fechaRegistro,
  });

  Map<String, dynamic> toJson() => {
        'cuenta': cuenta,
        'medidor': medidor,
        'lectura': lectura,
        'foto_fachada_path': fotoFachadaPath,
        'latitud': latitud, 'longitud': longitud, 'precision_gps': precision, 'fecha_registro': fechaRegistro,
      };
}
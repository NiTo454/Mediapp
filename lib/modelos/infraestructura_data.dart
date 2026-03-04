class InfraestructuraData {
  final String fotoFacturaPath;
  final List<String> fotosTrabajo;
  final String descripcion;
  final double latitud;
  final double longitud;
  final String? rutaAudioPath;
  final String fechaRegistro;

  InfraestructuraData({
    required this.fotoFacturaPath,
    required this.fotosTrabajo,
    required this.descripcion,
    required this.latitud,
    required this.longitud,
    this.rutaAudioPath,
    required this.fechaRegistro,
  });

  Map<String, dynamic> toJson() => {
        'foto_factura_path': fotoFacturaPath,
        'fotos_trabajo': fotosTrabajo,
        'descripcion': descripcion,
        'ruta_audio_path': rutaAudioPath,
        'latitud': latitud, 'longitud': longitud, 'fecha_registro': fechaRegistro,
      };
}
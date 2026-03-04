import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:flutter/services.dart';

/// Guarda una imagen en una carpeta propia de la app y opcionalmente en la galería
Future<String> guardarImagenEnTelefono(
  File imagen, {
  bool enGaleria = false,
}) async {
  try {
    // Obtener directorio de almacenamiento
    final Directory appDir = await getApplicationDocumentsDirectory();
    final String carpetaImagenes = '${appDir.path}/imagenes_medidor';
    final Directory dirImagenes = Directory(carpetaImagenes);
    if (!await dirImagenes.exists()) {
      await dirImagenes.create(recursive: true);
    }

    // Crear nombre único para la imagen
    final String nombreArchivo =
        'medidor_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final String rutaDestino = '${dirImagenes.path}/$nombreArchivo';

    // Copiar imagen
    await imagen.copy(rutaDestino);

    // Guardar en galería si se solicita
    if (enGaleria) {
      final permiso = await PhotoManager.requestPermissionExtend();
      if (permiso.isAuth) {
        final bytes = await imagen.readAsBytes();
        // ignore: unused_local_variable
        final result = await PhotoManager.editor.saveImage(
          bytes,
          filename: nombreArchivo,
        ); // This will throw an exception on failure instead of returning null.
      } else {
        throw PlatformException(
          code: 'permiso_denegado',
          message: 'Permiso para acceder a la galería denegado',
        );
      }
    }

    return rutaDestino;
  } catch (e) {
    throw PlatformException(
      code: 'guardar_imagen',
      message: 'Error al guardar la imagen: $e',
    );
  }
}

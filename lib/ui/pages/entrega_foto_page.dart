import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:io';

class EntregaFotoPage extends StatefulWidget {
  final Map<String, dynamic> datosQR;
  const EntregaFotoPage({super.key, required this.datosQR});

  @override
  State<EntregaFotoPage> createState() => _EntregaFotoPageState();
}

class _EntregaFotoPageState extends State<EntregaFotoPage> {
  File? _foto;
  Position? _posicion;
  bool _enviando = false;

  Future<void> _tomarFoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.camera);
    if (picked != null) {
      setState(() {
        _foto = File(picked.path);
      });
    }
  }

  Future<void> _obtenerCoordenadas() async {
    bool servicio = await Geolocator.isLocationServiceEnabled();
    if (!servicio) {
      await Geolocator.openLocationSettings();
      return;
    }
    LocationPermission permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
      if (permiso == LocationPermission.denied) return;
    }
    if (permiso == LocationPermission.deniedForever) return;
    final pos = await Geolocator.getCurrentPosition();
    setState(() {
      _posicion = pos;
    });
  }

  Future<void> _enviar() async {
    setState(() {
      _enviando = true;
    });
    // Aquí iría la lógica real de envío
    await Future.delayed(const Duration(seconds: 2));
    setState(() {
      _enviando = false;
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Datos enviados correctamente')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Foto y Coordenadas')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.camera_alt),
              label: const Text('Tomar Foto'),
              onPressed: _tomarFoto,
            ),
            if (_foto != null) ...[
              const SizedBox(height: 10),
              Image.file(_foto!, height: 180),
            ],
            const SizedBox(height: 20),
            ElevatedButton.icon(
              icon: const Icon(Icons.location_on),
              label: const Text('Obtener Coordenadas'),
              onPressed: _obtenerCoordenadas,
            ),
            if (_posicion != null) ...[
              const SizedBox(height: 10),
              Text('Lat: ${_posicion!.latitude}, Lng: ${_posicion!.longitude}'),
            ],
            const Spacer(),
            ElevatedButton.icon(
              icon: const Icon(Icons.send),
              label:
                  _enviando ? const Text('Enviando...') : const Text('Enviar'),
              onPressed: (_foto != null && _posicion != null && !_enviando)
                  ? _enviar
                  : null,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            ),
          ],
        ),
      ),
    );
  }
}

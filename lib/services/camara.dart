import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class CamaraFuncion {
  static final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
  );
  static bool _camaraLista = false;

  static Future<void> inicializarCamara() async {
    if (_camaraLista) return;
    await _controller.start();
    _camaraLista = true;
  }

  static Future<void> liberarCamara() async {
    if (!_camaraLista) return;
    await _controller.stop();
    _camaraLista = false;
  }

  static void dispose() {
    _controller.dispose();
  }

  static Widget crearVistaPrevia(BuildContext context, Function(String) onQR) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double borderLength = constraints.maxWidth * 0.7;
        return Stack(
          children: [
            MobileScanner(
              controller: _controller,
              onDetect: (capture) {
                final List<Barcode> barcodes = capture.barcodes;
                for (final barcode in barcodes) {
                  final code = barcode.rawValue;
                  if (code != null && code.trim().isNotEmpty) {
                    onQR(code);
                    break;
                  }
                }
              },
            ),
            // Fondo semitransparente fuera del recuadro
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _ScannerOverlayPainter(borderLength: borderLength),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static bool get camaraLista => _camaraLista;
}

class _ScannerOverlayPainter extends CustomPainter {
  final double borderLength;
  _ScannerOverlayPainter({required this.borderLength});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withAlpha((0.5 * 255).round())
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke;

    final borderRadius = 24.0;
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: borderLength,
      height: borderLength,
    );

    // Dibuja fondo oscuro fuera del recuadro
    final path = Path.combine(
      PathOperation.difference,
      Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height)),
      Path()
        ..addRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(borderRadius)),
        ),
    );
    canvas.drawPath(path, paint);

    // Dibuja el recuadro azul
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(borderRadius)),
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

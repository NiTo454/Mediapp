import 'package:flutter/material.dart';

class CustomScannerOverlay extends StatefulWidget {
  final Color color;
  final bool isActive;

  const CustomScannerOverlay({
    super.key,
    required this.color,
    required this.isActive,
  });

  @override
  State<CustomScannerOverlay> createState() => _CustomScannerOverlayState();
}

class _CustomScannerOverlayState extends State<CustomScannerOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<Alignment> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _animation = Tween<Alignment>(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ).animate(_animationController);
  }

  @override
  void didUpdateWidget(covariant CustomScannerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !_animationController.isAnimating) {
      _animationController.repeat(reverse: true);
    } else if (!widget.isActive && _animationController.isAnimating) {
      _animationController.stop();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final scanArea = (width < height ? width : height) * 0.7;
        final top = (height - scanArea) / 2;
        final left = (width - scanArea) / 2;

        return Stack(
          children: [
            // Efecto de desenfoque exterior
            ColorFiltered(
              colorFilter: ColorFilter.mode(
                Colors.black.withAlpha(102),
                BlendMode.srcOut,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.black,
                  backgroundBlendMode: BlendMode.dstOut,
                ),
                child: Container(
                  margin: EdgeInsets.only(
                    top: top,
                    left: left,
                  ),
                  width: scanArea,
                  height: scanArea,
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),

            // Marco del escáner
            Positioned(
              top: top,
              left: left,
              child: Container(
                width: scanArea,
                height: scanArea,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: widget.color.withAlpha(204),
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Stack(
                  children: [
                    // Esquinas
                    _buildCorner(
                        topLeft: true,
                        topRight: false,
                        bottomLeft: false,
                        bottomRight: false,
                        color: widget.color),
                    _buildCorner(
                        topLeft: false,
                        topRight: true,
                        bottomLeft: false,
                        bottomRight: false,
                        color: widget.color),
                    _buildCorner(
                        topLeft: false,
                        topRight: false,
                        bottomLeft: true,
                        bottomRight: false,
                        color: widget.color),
                    _buildCorner(
                        topLeft: false,
                        topRight: false,
                        bottomLeft: false,
                        bottomRight: true,
                        color: widget.color),
                    // Línea de escaneo animada
                    if (widget.isActive)
                      Align(
                        alignment: _animation.value,
                        child: Container(
                          width: scanArea - 20,
                          height: 2,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                widget.color.withAlpha(0),
                                widget.color,
                                widget.color.withAlpha(0)
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: widget.color.withAlpha(128),
                                blurRadius: 4,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Instrucciones
            Positioned(
              top: top + scanArea + 20,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  const Text(
                    "Escanea el código QR",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Apunta al código QR dentro del marco",
                    style: TextStyle(
                      color: Colors.white.withAlpha(204),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCorner({
    required bool topLeft,
    required bool topRight,
    required bool bottomLeft,
    required bool bottomRight,
    required Color color,
  }) {
    return Positioned(
      top: topLeft || topRight ? 0 : null,
      bottom: bottomLeft || bottomRight ? 0 : null,
      left: topLeft || bottomLeft ? 0 : null,
      right: topRight || bottomRight ? 0 : null,
      child: Container(
        width: 25,
        height: 25,
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: (topLeft || topRight) ? color : Colors.transparent,
              width: 3,
            ),
            bottom: BorderSide(
              color: (bottomLeft || bottomRight) ? color : Colors.transparent,
              width: 3,
            ),
            left: BorderSide(
              color: (topLeft || bottomLeft) ? color : Colors.transparent,
              width: 3,
            ),
            right: BorderSide(
              color: (topRight || bottomRight) ? color : Colors.transparent,
              width: 3,
            ),
          ),
        ),
      ),
    );
  }
}

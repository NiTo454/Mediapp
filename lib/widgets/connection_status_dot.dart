import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:mediapp/services/sync_provider.dart';
import 'package:mediapp/services/conectividad.dart';

class ConnectionStatusDot extends StatelessWidget {
  final double size;
  final Color color;

  const ConnectionStatusDot({
    super.key,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withAlpha(179), width: 1.5),
        boxShadow: [
          BoxShadow(color: color.withAlpha(179), blurRadius: 4),
        ],
      ),
    );
  }
}

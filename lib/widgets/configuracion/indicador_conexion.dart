// widgets/configuracion/connection_indicator.dart
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../../services/conectividad.dart';

class ConnectionIndicator extends StatelessWidget {
  final ConnectivityResult status;
  final Conectividad connectivityService;

  const ConnectionIndicator({
    super.key,
    required this.status,
    required this.connectivityService,
  });

  @override
  Widget build(BuildContext context) {
    final color = connectivityService.getStatusColor(status);
    final message = connectivityService.getStatusMessage(status);

    return Container(
      decoration: BoxDecoration(
        // ignore: deprecated_member_use
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(
          connectivityService.isConnected(status)
              ? Icons.cloud_done
              : Icons.cloud_off,
          color: color,
        ),
        title: Text(
          'Estado de conexión',
          style: TextStyle(fontWeight: FontWeight.bold, color: color),
        ),
        subtitle: Text(message, style: TextStyle(color: color)),
        trailing: connectivityService.isConnected(status)
            ? Icon(Icons.sync, color: color)
            : null,
      ),
    );
  }
}

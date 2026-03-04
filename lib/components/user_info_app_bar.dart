import 'package:flutter/material.dart';
import 'package:mediapp/components/animations.dart';
import 'package:mediapp/modelos/user_status.dart';
import 'package:mediapp/widgets/connection_status_dot.dart';
import 'package:mediapp/modelos/form_status.dart';

class UserInfoAppBar extends StatelessWidget {
  final String userName;
  final UserConnectionStatus status;

  const UserInfoAppBar({
    super.key,
    required this.userName,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final primaryColor = const Color.fromRGBO(44, 46, 116, 1);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha((0.12 * 255).round()),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: Colors.white.withAlpha((0.25 * 255).round()),
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildUserAvatar(primaryColor),
          const SizedBox(width: 8),
          Flexible(
            child: _buildUserInfo(),
          ),
          // --- CAMBIO AQUÍ ---
          // Quitamos el ícono de la flecha para que no parezca un botón desplegable
          // const SizedBox(width: 4),
          // Icon(Icons.arrow_drop_down, ...),
        ],
      ),
    );
  }

  Widget _buildUserAvatar(Color primaryColor) {
    // Este método no necesita cambios
    return CircleAvatar(
        radius: 14, child: Icon(Icons.person_outline_rounded, size: 16));
  }

  Widget _buildUserInfo() {
    // Definimos el color y el texto basado en el enum
    final Color statusColor;
    final String statusText;

    switch (status) {
      case UserConnectionStatus.online:
        statusColor = Colors.greenAccent;
        statusText = 'En línea';
        break;
      case UserConnectionStatus.noSignal:
        statusColor = Colors.orange;
        statusText = 'Desactivado';
        break;
      case UserConnectionStatus.offline:
      // ignore: unreachable_switch_default
      default:
        statusColor = Colors.grey;
        statusText = 'Sin sesión';
        break;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Este Text ahora funcionará porque su padre (Column) está dentro de un Flexible
        Text(
          userName,
          style: const TextStyle(
              fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
          overflow: TextOverflow.ellipsis, // Importante para nombres largos
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PulseAnimation(
                child: ConnectionStatusDot(size: 6, color: statusColor)),
            const SizedBox(width: 6),
            Text(
              statusText,
              style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withAlpha((0.9 * 255).round())),
            ),
          ],
        ),
      ],
    );
  }
}

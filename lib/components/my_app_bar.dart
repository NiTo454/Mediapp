import 'package:flutter/material.dart';
import 'package:mediapp/components/animations.dart';
import 'package:mediapp/modelos/user_status.dart';
import 'package:mediapp/widgets/connection_status_dot.dart';
import 'package:mediapp/components/user_info_app_bar.dart';
import 'package:mediapp/modelos/form_status.dart';

class MyAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String userName;
  final UserConnectionStatus userStatus;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;
  final bool showBackButton;

  const MyAppBar({
    super.key,
    required this.title,
    required this.userName,
    required this.userStatus,
    this.actions = const [],
    this.bottom,
    this.showBackButton = true,
  });

  @override
  Size get preferredSize => Size.fromHeight(
      kToolbarHeight + 16 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AppBar(
      automaticallyImplyLeading: showBackButton,
      bottom: bottom,
      title: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Text(
          title,
          key: ValueKey(title),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 22,
            color: Colors.white,
            letterSpacing: 0.8,
            shadows: [
              Shadow(
                blurRadius: 4,
                color: Colors.black26,
                offset: Offset(1, 1),
              ),
            ],
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),

      // Espacio flexible con gradiente mejorado
      flexibleSpace: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colorScheme.primary,
              colorScheme.primary.withBlue(130),
              colorScheme.primary.withBlue(140),
            ],
            stops: [0.0, 0.6, 1.0],
          ),
          // Eliminamos el boxShadow y el borderRadius de aquí.
          // La propiedad 'shape' y 'elevation' del AppBar padre se encargarán de esto.
        ),
        child: Container(
          // Este contenedor interior es para el segundo gradiente de superposición.
          // No debe tener borderRadius propio, ya que el AppBar.shape lo manejará.
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color.fromRGBO(255, 255, 255, 0.15),
                const Color.fromRGBO(255, 255, 255, 0.05),
                const Color.fromRGBO(0, 0, 0, 0.1),
              ],
            ),
          ),
        ),
      ),

      // Información del usuario a la derecha
      actions: [
        UserInfoAppBar(
          userName: userName,
          status: userStatus, // Pasamos el enum
        ),

        // Acciones adicionales
        ...actions.map((action) {
          return Padding(
            padding: const EdgeInsets.only(right: 8, top: 8, bottom: 8),
            child: FadeInAnimation(
              delay: const Duration(milliseconds: 300),
              child: action,
            ),
          );
        }),
      ],

      // Propiedades del AppBar
      elevation: 4, // Añadimos elevación para la sombra
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(16),
        ),
      ),
      iconTheme: const IconThemeData(color: Colors.white),
      actionsIconTheme: const IconThemeData(color: Colors.white),
      toolbarHeight: kToolbarHeight + 16,
    );
  }
}

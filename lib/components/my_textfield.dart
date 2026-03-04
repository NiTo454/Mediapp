import 'package:flutter/material.dart';

/// Campo de texto personalizado reutilizable para la aplicación.
/// Permite personalizar colores, estilos y visibilidad del texto.
///
/// [controller]: Controlador del campo de texto.
/// [hintText]: Texto de sugerencia.
/// [obscureText]: Si el texto debe ocultarse (por ejemplo, para contraseñas).
/// [hintStyle]: Estilo del texto de sugerencia.
/// [fillColor]: Color de fondo.
/// [textColor]: Color del texto.
/// [focusNode]: Nodo de foco opcional.
class MyTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final bool obscureText;
  final TextStyle? hintStyle;
  final Color? fillColor;
  final Color? textColor;
  final FocusNode? focusNode;

  const MyTextField({
    required this.controller,
    required this.hintText,
    required this.obscureText,
    this.hintStyle,
    this.fillColor,
    this.textColor,
    this.focusNode,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final azul = theme.colorScheme.primary;
    final gris = theme.colorScheme.tertiary;
    final fondo = fillColor ?? theme.colorScheme.surface;
    final texto = textColor ?? theme.colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        style: TextStyle(color: texto, fontSize: 16),
        focusNode: focusNode,
        cursorColor: azul,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: hintStyle ?? TextStyle(color: gris, fontSize: 16),
          filled: true,
          fillColor: fondo,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: azul.withAlpha((0.10 * 255).toInt()),
              width: 1.2,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: azul, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 18,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// Botón personalizado reutilizable para la aplicación.
/// Permite usar color sólido o gradiente, y estilos consistentes.
///
/// [text]: Texto a mostrar en el botón.
/// [onTap]: Callback al presionar el botón.
/// [color]: Color de fondo (si no se usa gradiente).
/// [textColor]: Color del texto.
/// [gradient]: Gradiente de fondo opcional.

class MyButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final Color? color;
  final Color? textColor;
  final Gradient? gradient;

  const MyButton({
    required this.text,
    required this.onTap,
    this.color,
    this.textColor,
    this.gradient,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final Gradient defaultGradient = isDark
        ? LinearGradient(
            colors: [theme.colorScheme.primary, theme.colorScheme.surface],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        : LinearGradient(
            colors: [theme.colorScheme.primary, theme.colorScheme.secondary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8),
      child: Container(
        decoration: BoxDecoration(
          gradient: gradient ?? defaultGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                color: theme.colorScheme.primary.withAlpha(
                  (0.08 * 255).toInt(),
                ),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
          ],
        ),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor:
                textColor ??
                (isDark
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onPrimary),
            minimumSize: const Size(double.infinity, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: isDark
                  ? BorderSide(color: theme.colorScheme.primary, width: 1.5)
                  : BorderSide.none,
            ),
            elevation: 0,
          ),
          onPressed: onTap,
          child: Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      ),
    );
  }
}

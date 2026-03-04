import 'package:flutter/material.dart';

/// Widget de título de usuario reutilizable con icono y acción opcional.
///
/// [text]: Texto a mostrar.
/// [onTap]: Acción al presionar el título.
class UserTittle extends StatelessWidget {
  final String text;
  final void Function()? onTap;

  const UserTittle({super.key, required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isDark
              ? theme.colorScheme.surface
              : theme.colorScheme.secondary,
          borderRadius: BorderRadius.circular(12),
          border: isDark
              ? Border.all(color: theme.colorScheme.primary, width: 1.2)
              : null,
        ),
        margin: const EdgeInsets.symmetric(horizontal: 25, vertical: 5),
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Icon(Icons.person, color: theme.colorScheme.primary),
            ),
            Text(
              text,
              style: TextStyle(
                color: isDark
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

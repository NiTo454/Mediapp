import 'package:flutter/material.dart';

/// Checkbox animado y estilizado reutilizable para formularios.
class AnimatedCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color activeColor;
  final String label;
  const AnimatedCheckbox({
    required this.value,
    required this.onChanged,
    required this.activeColor,
    required this.label,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return StatefulBuilder(
      builder: (context, setState) {
        bool isHovered = false;
        return MouseRegion(
          onEnter: (_) => setState(() => isHovered = true),
          onExit: (_) => setState(() => isHovered = false),
          child: GestureDetector(
            onTap: () => onChanged(!value),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: isDark ? theme.colorScheme.surface : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (value || isHovered)
                          ? theme.colorScheme.primary
                          : (isDark
                                ? theme.colorScheme.secondary
                                : const Color(0xFFbdbdbd)),
                      width: 2.2,
                    ),
                  ),
                  child: value
                      ? Icon(
                          Icons.check,
                          color: theme.colorScheme.primary,
                          size: 20,
                        )
                      : null,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: isDark
                        ? theme.colorScheme.primary
                        : theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

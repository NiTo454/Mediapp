import 'package:flutter/material.dart';
import 'package:mediapp/ui/navigation/page_index.dart';

class AppBottomNavigationBar extends StatelessWidget {
  final PageIndex currentIndex;
  final ValueChanged<PageIndex> onTap;

  const AppBottomNavigationBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedColor = theme.colorScheme.primary;
    final unselectedColor = theme.colorScheme.onSurface.withAlpha(153);

    // Se reordenan y seleccionan los ítems de la barra de navegación.
    final items = [
      {
        'icon': Icons.receipt_long_outlined,
        'label': 'Entregas',
        'index': PageIndex.recibos
      },
      {
        'icon': Icons.speed_outlined,
        'label': 'Medidor',
        'index': PageIndex.medidor
      },
      {
        'icon': Icons.cut_outlined,
        'label': 'Cortes',
        'index': PageIndex.cortes
      },
      {
        'icon': Icons.note_alt,
        'label': 'Notif.',
        'index': PageIndex.adeudos
      },
      {
        'icon': Icons.home_outlined,
        'label': 'Inicio',
        'index': PageIndex.inicio
      },
    ];

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha((0.1 * 255).round()),
            blurRadius: 8,
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: items.map((item) {
            final PageIndex itemIndex = item['index'] as PageIndex;
            return _AnimatedNavIcon(
              iconData: item['icon'] as IconData,
              label: item['label'] as String,
              isSelected: itemIndex == currentIndex,
              selectedColor: selectedColor,
              unselectedColor: unselectedColor,
              onTap: () => onTap(itemIndex),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _AnimatedNavIcon extends StatelessWidget {
  final IconData iconData;
  final String label;
  final bool isSelected;
  final Color selectedColor;
  final Color unselectedColor;
  final VoidCallback onTap;

  const _AnimatedNavIcon({
    required this.iconData,
    required this.label,
    required this.isSelected,
    required this.selectedColor,
    required this.unselectedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                iconData,
                color: isSelected ? selectedColor : unselectedColor,
                size: 26,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? selectedColor : unselectedColor,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
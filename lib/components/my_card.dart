import 'package:flutter/material.dart';

class MyCard extends StatelessWidget {
  final String title;
  final String content;
  final EdgeInsetsGeometry? margin;

  // ✅ nuevos campos opcionales
  final Widget? trailing;
  final Widget? footer;

  const MyCard({
    super.key,
    required this.title,
    required this.content,
    this.margin,
    this.trailing,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: margin ?? const EdgeInsets.all(8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 8),
            Text(content),
            if (footer != null) ...[const SizedBox(height: 8), footer!],
          ],
        ),
      ),
    );
  }
}

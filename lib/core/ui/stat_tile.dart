import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A single figure on a card, e.g. "Today's sales / RM 1,240.00".
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.icon,
    this.valueColor,
  });

  final String label;
  final String value;
  final String? caption;
  final IconData? icon;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: BBColors.orange),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(label,
                      style: text.labelLarge?.copyWith(color: BBColors.muted)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: text.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: valueColor ?? BBColors.charcoal,
              ),
            ),
            if (caption != null) ...[
              const SizedBox(height: 4),
              Text(caption!,
                  style: text.bodySmall?.copyWith(color: BBColors.muted)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Lays tiles out in as many columns as fit (min tile width 220 px).
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.minTileWidth = 220});

  final List<Widget> children;
  final double minTileWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      const gap = 12.0;
      final columns =
          ((constraints.maxWidth + gap) / (minTileWidth + gap)).floor().clamp(1, 6);
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final c in children) SizedBox(width: width, child: c),
        ],
      );
    });
  }
}

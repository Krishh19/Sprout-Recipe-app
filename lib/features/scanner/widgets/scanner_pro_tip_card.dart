import 'package:flutter/material.dart';

import '../../../design/typography.dart';
import '../../../design/theme.dart';

class ScannerProTipCard extends StatelessWidget {
  const ScannerProTipCard({super.key});
  @override
  Widget build(BuildContext context) {
    final colors =
        Theme.of(context).extension<SproutColorScheme>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? SproutColorScheme.dark
            : SproutColorScheme.light);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(Icons.lightbulb_outline_rounded, color: colors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Check for missed items in the next step. You can edit the list by hand.',
              style: SproutTypography.small(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

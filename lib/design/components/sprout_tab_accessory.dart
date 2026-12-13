import 'package:flutter/material.dart';

import '../colors.dart';
import '../radii.dart';
import '../typography.dart';

class SproutTabAccessory extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onOpen;
  final VoidCallback? onShowTabs;

  const SproutTabAccessory({
    super.key,
    required this.icon,
    required this.label,
    required this.onOpen,
    this.onShowTabs,
  });

  @override
  Widget build(BuildContext context) {
    final border = SproutRadii.borderPill;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: SproutColors.surface.withValues(alpha: 0.97),
        shape: RoundedRectangleBorder(
          borderRadius: border,
          side: BorderSide(color: SproutColors.sage.withValues(alpha: 0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        shadowColor: SproutColors.forestGreen.withValues(alpha: 0.2),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: SproutColors.accent.withValues(alpha: 0.12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            icon,
                            size: 17,
                            color: SproutColors.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SproutTypography.bodyBold(
                            color: SproutColors.primaryInk,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: SproutColors.secondaryInk,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (onShowTabs != null) ...[
              Container(
                width: 1,
                height: 24,
                color: SproutColors.sage.withValues(alpha: 0.35),
              ),
              IconButton(
                tooltip: 'Show tabs',
                onPressed: onShowTabs,
                icon: const Icon(Icons.expand_less),
              ),
              const SizedBox(width: 4),
            ],
          ],
        ),
      ),
    );
  }
}

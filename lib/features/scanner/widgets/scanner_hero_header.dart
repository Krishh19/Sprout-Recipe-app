import '../../../design/components/living_sprout.dart';

import 'package:flutter/material.dart';

import '../../../design/colors.dart';
import '../../../design/sprout_assets.dart';
import '../../../design/typography.dart';

import '../../../design/motion.dart';

class ScannerHeroHeader extends StatelessWidget {
  final bool isAnalyzing;
  const ScannerHeroHeader({super.key, required this.isAnalyzing});

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 370;
    final title = SproutTypography.h2().copyWith(
      fontSize: compact ? 22 : 25,
      height: 1.12,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
      child: AnimatedSwitcher(
        duration: SproutMotion.scaled(context, SproutMotion.medium),
        child: Row(
          key: ValueKey(isAnalyzing),
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isAnalyzing)
                    Text('Checking your photo', style: title)
                  else ...[
                    Text("What's in your", style: title),
                    Text('kitchen today?', style: title),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    isAnalyzing
                        ? 'You can review the ingredients before saving.'
                        : 'Take a photo or add ingredients to find recipes.',
                    style: SproutTypography.small(
                      color: SproutColors.primaryInk,
                    ),
                  ),
                ],
              ),
            ),
            LivingSprout(SproutAssets.mascotScan, size: compact ? 84 : 112),
          ],
        ),
      ),
    );
  }
}

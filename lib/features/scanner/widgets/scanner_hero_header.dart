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
    final title = compact ? SproutTypography.h2() : SproutTypography.h1();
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
                  Semantics(
                    header: true,
                    liveRegion: isAnalyzing,
                    child: Text(
                      isAnalyzing
                          ? 'Finding ingredients…'
                          : 'Scan your groceries',
                      style: title,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isAnalyzing
                        ? 'Review the list before adding it to your pantry.'
                        : 'Use a photo or barcode to find recipes.',
                    style: SproutTypography.small(
                      color: SproutColors.primaryInk,
                    ),
                  ),
                ],
              ),
            ),
            LivingSprout(SproutAssets.mascotScan, size: compact ? 64 : 84),
          ],
        ),
      ),
    );
  }
}

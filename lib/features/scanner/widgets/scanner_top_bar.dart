import 'package:flutter/material.dart';

import '../../../design/colors.dart';

import '../../../design/radii.dart';
import '../../../design/sprout_assets.dart';
import '../../../design/typography.dart';

class ScannerTopBar extends StatelessWidget {
  final bool isAnalyzing;
  final VoidCallback? onCancel;

  const ScannerTopBar({super.key, required this.isAnalyzing, this.onCancel});

  void _showHowItWorks(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        decoration: BoxDecoration(
          color: SproutColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: SproutColors.sage.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Image.asset(
                  SproutAssets.scanMascotSitting,
                  width: 44,
                  height: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'How Sprout Scanner Works',
                        style: SproutTypography.h3(),
                      ),
                      Text(
                        'From a photo to a recipe',
                        style: SproutTypography.caption(
                          color: SproutColors.secondaryInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildStepRow(
              number: '1',
              title: 'Snap your ingredients',
              desc: 'Point your camera at vegetables, herbs, or pantry items.',
            ),
            const SizedBox(height: 14),
            _buildStepRow(
              number: '2',
              title: 'Check the results',
              desc: 'Gemini reviews the photo. Correct any missed or misidentified items.',
            ),
            const SizedBox(height: 14),
            _buildStepRow(
              number: '3',
              title: 'Find recipes',
              desc:
                  'Add the ingredients to your pantry to see matching dishes.',
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: SproutColors.sproutGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: SproutRadii.borderPill,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Got it!',
                  style: SproutTypography.bodyBold(color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepRow({
    required String number,
    required String title,
    required String desc,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: SproutColors.sproutGreen,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: SproutTypography.smallBold(color: Colors.white),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: SproutTypography.body(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: SproutTypography.small(color: SproutColors.secondaryInk),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 12, 0),
        child: Row(
          children: [
            Expanded(child: Text('sprout', style: SproutTypography.h3())),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: SproutColors.primaryInk,
              ),
              onPressed: isAnalyzing
                  ? onCancel
                  : () => _showHowItWorks(context),
              icon: Icon(
                isAnalyzing ? Icons.close_rounded : Icons.help_outline_rounded,
                size: 18,
              ),
              label: Text(
                isAnalyzing ? 'Cancel' : 'How it works?',
                style: SproutTypography.smallBold(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

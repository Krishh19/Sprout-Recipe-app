import 'package:flutter/material.dart';

import '../../design/colors.dart';
import '../../design/motion.dart';
import '../../design/sprout_assets.dart';
import '../../design/typography.dart';

class SproutSplashScreen extends StatelessWidget {
  final VoidCallback? onRetry;

  const SproutSplashScreen({super.key, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final canvas = dark ? SproutColors.nightSurface : SproutColors.warmPaper;
    final ink = dark ? SproutColors.nightPrimaryInk : SproutColors.forestGreen;
    return Scaffold(
      backgroundColor: canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: .94, end: 1),
                  duration: SproutMotion.scaled(context, SproutMotion.fast),
                  curve: SproutMotion.emphasized,
                  builder: (context, scale, mark) =>
                      Transform.scale(scale: scale, child: mark),
                  child: SizedBox.square(
                    dimension: 102,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFF203F2D),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(17),
                        child: Image.asset(
                          SproutAssets.launchMark,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'sprout',
                  style: SproutTypography.h1(color: ink).copyWith(fontSize: 45),
                ),
                if (onRetry == null)
                  Semantics(
                    label: 'Opening Sprout',
                    liveRegion: true,
                    child: const SizedBox.shrink(),
                  )
                else ...[
                  const SizedBox(height: 18),
                  Text(
                    'Could not open Sprout.',
                    style: SproutTypography.body(color: ink),
                  ),
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

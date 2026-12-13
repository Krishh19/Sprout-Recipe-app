import 'package:flutter/material.dart';

import '../motion.dart';
import '../theme.dart';
import '../typography.dart';

/// Paper colors for the illustrated sections. Artwork keeps its original hues.
enum SproutTint {
  mango(0xFFFFE397, 0xFF503F22),
  mint(0xFFCDEBC8, 0xFF214635),
  peach(0xFFFFD3B8, 0xFF523328),
  lilac(0xFFDED7FA, 0xFF383451),
  sky(0xFFCDEBFF, 0xFF1C3949);

  const SproutTint(this.light, this.dark);
  final int light, dark;
  Color of(BuildContext context) =>
      Color(Theme.of(context).brightness == Brightness.dark ? dark : light);
}

class SproutIllustration extends StatelessWidget {
  final String asset;
  final double size;
  const SproutIllustration(this.asset, {super.key, this.size = 88});

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
    if (MediaQuery.disableAnimationsOf(context)) return image;
    return TweenAnimationBuilder<double>(
      key: ValueKey(asset),
      duration: const Duration(milliseconds: 490),
      tween: Tween(begin: 0, end: 1),
      curve: Curves.easeOutBack,
      child: image,
      builder: (_, t, child) => Transform.rotate(
        angle: (t - 1) * .14,
        alignment: Alignment.bottomCenter,
        child: Transform.scale(scale: .78 + .22 * t, child: child),
      ),
    );
  }
}

class SproutPageTitle extends StatelessWidget {
  final String title, asset;
  final String? subtitle;
  final Widget? action;
  final SproutTint tint;
  const SproutPageTitle({
    super.key,
    required this.title,
    required this.asset,
    this.subtitle,
    this.action,
    this.tint = SproutTint.mint,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.sproutColors;
    return SproutFadeSlideIn(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tint.of(context),
          borderRadius: BorderRadius.circular(26),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              SproutIllustration(asset, size: 60),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: SproutTypography.h2(color: palette.textPrimary)
                          .copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: SproutTypography.small(
                          color: palette.textPrimary,
                        ),
                      ),
                  ],
                ),
              ),
              ?action,
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme.dart';

class SproutFrost extends StatelessWidget {
  final Widget child;
  final double radius;
  const SproutFrost({super.key, required this.child, this.radius = 26});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final corners = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: const [
          BoxShadow(
            color: Color(0x23153529),
            blurRadius: 22,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            foregroundDecoration: BoxDecoration(
              borderRadius: corners,
              border: Border.all(
                color: Colors.white.withValues(alpha: dark ? .21 : .85),
              ),
            ),
            color: (dark ? context.sproutColors.surface : Colors.white)
                .withValues(
                  alpha: MediaQuery.highContrastOf(context)
                      ? 1
                      : dark
                      ? .82
                      : .72,
                ),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}

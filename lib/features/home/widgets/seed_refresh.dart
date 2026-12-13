import 'package:flutter/material.dart';

import '../../../design/motion.dart';
import '../../../design/sprout_haptics.dart';

class SeedRefresh extends StatefulWidget {
  final RefreshCallback onRefresh;
  final Widget child;
  const SeedRefresh({super.key, required this.onRefresh, required this.child});
  @override
  State<SeedRefresh> createState() => _SeedRefreshState();
}

class _SeedRefreshState extends State<SeedRefresh> {
  final ValueNotifier<RefreshIndicatorStatus?> status = ValueNotifier(null);
  @override
  void dispose() {
    status.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      RefreshIndicator.noSpinner(
        onRefresh: widget.onRefresh,
        onStatusChange: (v) {
          if (!mounted) return;
          if (v == RefreshIndicatorStatus.armed) SproutHaptics.selection();
          status.value = v;
        },
        child: widget.child,
      ),
      Positioned(
        top: MediaQuery.paddingOf(context).top + 14,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: Center(
            child: ValueListenableBuilder(
              valueListenable: status,
              builder: (_, s, child) {
                final show =
                    s != null &&
                    s != RefreshIndicatorStatus.canceled &&
                    s != RefreshIndicatorStatus.done;
                return AnimatedScale(
                  scale: show ? 1 : 0,
                  duration: SproutMotion.scaled(context, SproutMotion.medium),
                  curve: SproutMotion.entrance,
                  child: show
                      ? Semantics(
                          liveRegion: true,
                          label: s == RefreshIndicatorStatus.drag
                              ? 'Pull to refresh'
                              : 'Refreshing recipes',
                          child: Material(
                            color: const Color(0xfffffae9),
                            shape: const CircleBorder(),
                            elevation: 5,
                            child: TweenAnimationBuilder<double>(
                              duration: SproutMotion.scaled(
                                context,
                                SproutMotion.settle,
                              ),
                              curve: SproutMotion.bounce,
                              tween: Tween(
                                begin: 0,
                                end: s == RefreshIndicatorStatus.drag ? .32 : 1,
                              ),
                              builder: (_, v, child) => CustomPaint(
                                painter: _Seed(v),
                                size: const Size.square(58),
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.square(dimension: 58),
                );
              },
            ),
          ),
        ),
      ),
    ],
  );
}

class _Seed extends CustomPainter {
  final double growth;
  _Seed(this.growth);
  @override
  void paint(Canvas c, Size size) {
    c.translate(29, 41);
    c.drawOval(
      const Rect.fromLTWH(-10, -4, 20, 9),
      Paint()..color = const Color(0xff9b593a),
    );
    c.scale(growth);
    c.drawLine(
      Offset.zero,
      const Offset(0, -19),
      Paint()
        ..color = const Color(0xff20573d)
        ..strokeWidth = 3,
    );
    for (final side in [-1, 1]) {
      c.save();
      c.scale(side.toDouble(), 1);
      c.translate(0, side < 0 ? -14 : -19);
      c.drawPath(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(2, -14, 17, -12)
          ..quadraticBezierTo(14, 2, 0, 0),
        Paint()
          ..color = side < 0
              ? const Color(0xff5bba68)
              : const Color(0xff1d8053),
      );
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Seed old) => growth != old.growth;
}

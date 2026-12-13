import 'package:flutter/physics.dart';
import 'package:flutter/material.dart';

/// Sprout motion system — one place for every duration & curve.
///
/// Timings opt out when the platform's
/// "disable animations" accessibility setting is on.
class SproutMotion {
  SproutMotion._();

  // Durations
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);

  // Curves
  static const Curve emphasized = Curves.easeOutCubic;
  static const Curve entrance = Curves.easeOutQuart;
  static const Curve bounce = _ReleaseSpring();
  static const Duration settle = Duration(milliseconds: 460);
  static const Duration reveal = Duration(milliseconds: 680);

  /// Honors the OS "reduce motion" accessibility setting.
  static Duration scaled(BuildContext context, Duration duration) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Duration.zero;
    }
    return duration;
  }
}

/// Staggered entrance: fades in while sliding up slightly.
///
/// Use [index] to stagger sibling entrances by 50ms each.
class SproutFadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final Duration staggerDelay;
  final Offset beginOffset;

  const SproutFadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = SproutMotion.slow,
    this.staggerDelay = const Duration(milliseconds: 50),
    this.beginOffset = const Offset(0, 0.05),
  });

  @override
  State<SproutFadeSlideIn> createState() => _SproutFadeSlideInState();
}

class _SproutFadeSlideInState extends State<SproutFadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    final delay = widget.staggerDelay * widget.index.clamp(0, 8);
    final total = widget.duration + delay;
    _controller = AnimationController(vsync: this, duration: total);
    final start = total == Duration.zero
        ? 0.0
        : delay.inMicroseconds / total.inMicroseconds;
    final curved = _controller.drive(
      CurveTween(curve: Interval(start, 1, curve: SproutMotion.entrance)),
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _offset = Tween<Offset>(
      begin: widget.beginOffset,
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        widget.duration == Duration.zero) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && !_controller.isCompleted) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}

/// Sample a damped spring on a fixed timeline for implicit animations.
class _ReleaseSpring extends Curve {
  const _ReleaseSpring();
  static final _spring = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 240, damping: 21),
    0,
    1,
    0,
  );
  @override
  double transformInternal(double t) => _spring.x(t * .62);
}

class SproutPop extends StatelessWidget {
  final Widget child;
  const SproutPop({super.key, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: .66, end: 1),
    duration: SproutMotion.scaled(context, SproutMotion.settle),
    curve: SproutMotion.bounce,
    child: child,
    builder: (_, value, child) => Transform.scale(scale: value, child: child),
  );
}

class SproutChange extends StatelessWidget {
  final Widget child;
  const SproutChange({super.key, required this.child});
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: SproutMotion.scaled(context, SproutMotion.medium),
    transitionBuilder: (child, a) => FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, .18),
          end: Offset.zero,
        ).animate(a),
        child: child,
      ),
    ),
    child: child,
  );
}

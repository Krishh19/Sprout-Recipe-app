import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../sprout_assets.dart';
import '../motion.dart';

/// The source illustrations have different aspect ratios. Paint details in
/// original image coordinates so they stay registered with BoxFit.contain.
class LivingSprout extends StatefulWidget {
  final String asset;
  final double size;
  final bool sleepy;
  const LivingSprout(
    this.asset, {
    super.key,
    required this.size,
    this.sleepy = false,
  });
  @override
  State<LivingSprout> createState() => _LivingSproutState();
}

class _LivingSproutState extends State<LivingSprout>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  Timer? _idle;
  bool _active = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (active == _active) return;
    _active = active;
    _idle?.cancel();
    if (active) {
      _motion.forward(from: 0);
      // Rest between gestures, with no frame callbacks while still.
      _idle = Timer.periodic(const Duration(milliseconds: 4350), (_) {
        if (!_motion.isAnimating) _motion.forward(from: 0);
      });
    } else {
      _motion.reset();
    }
  }

  @override
  void didUpdateWidget(LivingSprout old) {
    super.didUpdateWidget(old);
    if (_active && (old.asset != widget.asset || old.sleepy != widget.sleepy)) {
      _motion.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _idle?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asset = widget.asset;
    final wave = asset == SproutAssets.mascotWave && !widget.sleepy && _active;
    final photo = Image.asset(
      asset,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
    final success = asset == SproutAssets.mascotSuccess;
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _motion,
          child: wave
              ? ClipPath(clipper: const _Sleeve(false), child: photo)
              : photo,
          builder: (_, child) {
            final t = _motion.value;
            final breath = math.pow(math.sin(math.pi * t), 2).toDouble();
            final search = asset == SproutAssets.mascotScan;
            final hop = success && t < .62
                ? math.sin(math.pi * t / .62).abs()
                : 0.0;
            return Transform.translate(
              offset: Offset(
                search ? math.sin(t * math.pi * 2) * breath * 6 : 0,
                -hop * 9,
              ),
              child: Transform.rotate(
                alignment: Alignment.bottomCenter,
                angle:
                    breath *
                    (search
                        ? -.085
                        : widget.sleepy
                        ? .055
                        : -.025),
                child: Transform.scale(
                  alignment: Alignment.bottomCenter,
                  scaleY: 1 + .027 * breath,
                  scaleX: 1 - .012 * breath,
                  child: CustomPaint(
                    foregroundPainter: _Expression(asset, t, widget.sleepy),
                    child: Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        ?child,
                        if (wave)
                          Transform.rotate(
                            alignment: const Alignment(.42, .29),
                            angle: .22 * math.sin(t * math.pi * 6) * breath,
                            child: ClipPath(
                              clipper: const _Sleeve(true),
                              child: Image.asset(
                                asset,
                                cacheWidth: 353,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

Rect _fit(Size source, Size box) => Alignment.center.inscribe(
  applyBoxFit(BoxFit.contain, source, box).destination,
  Offset.zero & box,
);

class _Sleeve extends CustomClipper<Path> {
  final bool arm;
  const _Sleeve(this.arm);
  @override
  Path getClip(Size size) {
    final r = _fit(const Size(353, 434), size);
    final path = Path()
      ..moveTo(251, 292)
      ..quadraticBezierTo(290, 263, 293, 203)
      ..lineTo(310, 185)
      ..lineTo(353, 185)
      ..lineTo(353, 310)
      ..lineTo(257, 308)
      ..close();
    final shape = path
        .transform(
          Matrix4.diagonal3Values(r.width / 353, r.height / 434, 1).storage,
        )
        .shift(r.topLeft);
    return arm
        ? shape
        : Path.combine(
            PathOperation.difference,
            Path()..addRect(Offset.zero & size),
            shape,
          );
  }

  @override
  bool shouldReclip(_Sleeve old) => old.arm != arm;
}

class _Expression extends CustomPainter {
  final String asset;
  final double t;
  final bool sleepy;
  _Expression(this.asset, this.t, this.sleepy);
  @override
  void paint(Canvas canvas, Size size) {
    final wave = asset == SproutAssets.mascotWave;
    final idle = asset == SproutAssets.mascotIdle;
    final curious = asset == SproutAssets.mascotThinking;
    final blink = sleepy ? 1.0 : (1 - (t - .48).abs() * 19).clamp(0.0, 1.0);
    if ((wave || idle || curious) && blink > 0) {
      final rect = _fit(
        wave
            ? const Size(353, 434)
            : idle
            ? const Size(328, 445)
            : const Size(334, 445),
        size,
      );
      canvas.save();
      canvas.translate(rect.left, rect.top);
      canvas.scale(rect.height / (wave ? 434 : 445));
      final eyes = wave
          ? const [Offset(157, 238), Offset(245, 204)]
          : idle
          ? const [Offset(144, 279), Offset(238, 247)]
          : const [Offset(138, 260), Offset(231, 231)];
      for (final center in eyes) {
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(-.31);
        final lid = Paint()..color = const Color(0xfffff7be);
        for (final sign in [-1, 1]) {
          canvas.save();
          canvas.scale(1, sign.toDouble());
          canvas.drawRect(Rect.fromLTRB(-17, -21, 17, -21 + 22 * blink), lid);
          canvas.restore();
        }
        if (blink > .72) {
          canvas.drawPath(
            Path()
              ..moveTo(-13, 0)
              ..quadraticBezierTo(0, 12, 13, 0),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 5
              ..strokeCap = StrokeCap.round
              ..color = const Color(0xff351c13),
          );
        }
        canvas.restore();
      }
      canvas.restore();
    }
    if (asset == SproutAssets.mascotCooking && t > 0 && t < 1) {
      for (int i = 0; i < 3; i++) {
        final phase = (t + i / 3) % 1;
        final x = size.width * (.17 + i * .08);
        final y = size.height * (.72 - .38 * phase);
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..relativeCubicTo(-9, -7, 10, -10, 1, -18),
          Paint()
            ..color = Colors.white.withValues(
              alpha: .9 * math.sin(phase * math.pi) * math.sin(t * math.pi),
            )
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round
            ..style = PaintingStyle.stroke,
        );
      }
    }
    if (asset == SproutAssets.mascotScan && t > 0 && t < 1) {
      final r = _fit(const Size(334, 428), size);
      final lens = r.topLeft + Offset(r.width * .56, r.height * .61);
      canvas.drawCircle(
        lens,
        r.width * (.19 + .14 * t),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: math.sin(t * math.pi) * .9),
      );
    }
    if (sleepy) {
      final text = TextPainter(
        text: TextSpan(
          text: 'z Z',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: size.width * .12,
            color: const Color(0xff94734b),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(
        canvas,
        Offset(
          size.width * .02,
          size.height * (.45 - .04 * math.sin(t * math.pi)),
        ),
      );
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_Expression old) =>
      old.asset != asset || old.t != t || old.sleepy != sleepy;
}

class SproutCelebration extends StatelessWidget {
  final Widget child;
  const SproutCelebration({super.key, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: SproutMotion.scaled(context, const Duration(milliseconds: 1050)),
    child: child,
    builder: (_, v, child) =>
        CustomPaint(foregroundPainter: _Confetti(v), child: child),
  );
}

class _Confetti extends CustomPainter {
  final double t;
  _Confetti(this.t);
  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final center = size.center(Offset.zero);
    const colors = [
      Color(0xffffbd37),
      Color(0xff50b783),
      Color(0xfff88d6a),
      Color(0xff9780ea),
    ];
    for (var i = 0; i < 22; i++) {
      final angle = i * 2.4;
      final radius =
          size.shortestSide *
          (.22 + .65 * Curves.easeOut.transform(t)) *
          (1 - i % 3 * .1);
      canvas.save();
      canvas.translate(
        center.dx + math.cos(angle) * radius,
        center.dy +
            math.sin(angle) * radius +
            size.height * (t * t * .55 - t * .33),
      );
      canvas.rotate(angle + 5 * t);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-2, -4, 4, 8),
          const Radius.circular(2),
        ),
        Paint()..color = colors[i % 4].withValues(alpha: 1 - t * t),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Confetti old) => old.t != t;
}

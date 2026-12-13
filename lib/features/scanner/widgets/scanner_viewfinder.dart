import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../design/colors.dart';
import '../../../design/sprout_assets.dart';
import '../../../design/typography.dart';
import 'sprout_scanner_overlay.dart';

class ScannerViewfinder extends StatefulWidget {
  final bool isAnalyzing;
  final Uint8List? capturedImageBytes;
  final VoidCallback? onCameraTap;
  final VoidCallback? onGalleryTap;

  const ScannerViewfinder({
    super.key,
    required this.isAnalyzing,
    this.capturedImageBytes,
    this.onCameraTap,
    this.onGalleryTap,
  });

  @override
  State<ScannerViewfinder> createState() => _ScannerViewfinderState();
}

class _ScannerViewfinderState extends State<ScannerViewfinder>
    with TickerProviderStateMixin {
  late AnimationController _laserController;
  late Animation<double> _laserAnimation;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    // Laser scan beam: moves top to bottom and repeats during analysis
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _laserAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _laserController, curve: Curves.easeInOutSine),
    );

    // Subtle pulse for active status indicator
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotion();
  }

  @override
  void didUpdateWidget(covariant ScannerViewfinder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAnalyzing != oldWidget.isAnalyzing) _updateMotion();
  }

  void _updateMotion() {
    if (!TickerMode.valuesOf(context).enabled ||
        MediaQuery.disableAnimationsOf(context)) {
      _laserController.stop();
      _laserController.value = widget.isAnalyzing ? .5 : 1;
      _pulseController.stop();
      return;
    }
    if (widget.isAnalyzing) {
      _laserController.repeat(reverse: true);
      _pulseController.repeat(reverse: true);
    } else {
      _pulseController.reset();
      _laserController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _laserController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark ||
        SproutColors.isDarkMode;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20.0),
      height: 232,
      decoration: BoxDecoration(
        color: isDark ? SproutColors.nightSurface : SproutColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFC8E6C9),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.40)
                : const Color(0xFF8FA486).withValues(alpha: 0.20),
            blurRadius: 18,
            spreadRadius: 1,
            offset: const Offset(0, 5),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Background Image Layer: Captured photo when analyzing, else clean preview backdrop
            if (widget.isAnalyzing &&
                widget.capturedImageBytes != null &&
                widget.capturedImageBytes!.isNotEmpty)
              Image.memory(
                widget.capturedImageBytes!,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => Image.asset(
                  SproutAssets.scannerFreshBackdrop,
                  fit: BoxFit.cover,
                ),
              )
            else
              Image.asset(
                SproutAssets.scannerFreshBackdrop,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: isDark
                      ? SproutColors.nightElevatedSurface
                      : SproutColors.sproutGreen.withValues(alpha: 0.1),
                  child: const Center(
                    child: Icon(
                      Icons.camera_alt_outlined,
                      size: 44,
                      color: SproutColors.sage,
                    ),
                  ),
                ),
              ),

            // 2. Dark Vignette Gradient for high contrast on guides
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.16),
                    Colors.transparent,
                    Colors.black.withValues(
                      alpha: widget.isAnalyzing ? 0.38 : 0.44,
                    ),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),

            RepaintBoundary(
              child: CustomPaint(
                painter: _FocusSweep(_laserAnimation, widget.isAnalyzing),
              ),
            ), // 4. Unified Symmetrical Scanner Corner Brackets
            SproutScannerOverlay(
              isAnalyzing: widget.isAnalyzing,
              margin: 18.0,
              armLength: 28.0,
              cornerRadius: 14.0,
              strokeWidth: 3.2,
            ),

            // 5. Analyzing State: Animated Laser Beam & Status Pill
            if (widget.isAnalyzing) ...[
              // Scanning Status Pill Badge (Top Left)
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xE6133118),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF69F0AE).withValues(alpha: 0.6),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF69F0AE).withValues(alpha: 0.30),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedBuilder(
                        animation: _pulseAnimation,
                        builder: (context, _) {
                          return Transform.scale(
                            scale: _pulseAnimation.value,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF69F0AE),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0xFF69F0AE),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Analyzing ingredients with AI...',
                        style: SproutTypography.caption(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ).copyWith(letterSpacing: 0.3, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              // 6. Idle State: Clean, concise guidance inside overlay's safe area
              Positioned(
                bottom: 20,
                left: 20,
                right: 20,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.58),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.center_focus_strong_rounded,
                          color: Color(0xFF69F0AE),
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Point at ingredients',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SproutTypography.caption(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ).copyWith(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FocusSweep extends CustomPainter {
  final Animation<double> phase;
  final bool analyzing;
  _FocusSweep(this.phase, this.analyzing) : super(repaint: phase);
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(18);
    final frame = RRect.fromRectAndRadius(bounds, const Radius.circular(14));
    canvas.drawDRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      frame,
      Paint()..color = Colors.black26,
    );
    canvas.clipRRect(frame);
    final center = bounds.center;
    final paint = Paint()
      ..color = Colors.white70
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center - const Offset(6, 0),
      center + const Offset(6, 0),
      paint,
    );
    canvas.drawLine(
      center - const Offset(0, 6),
      center + const Offset(0, 6),
      paint,
    );
    final v = phase.value;
    final opacity = analyzing ? 1.0 : (4 * v * (1 - v)).clamp(0.0, 1.0);
    final y = bounds.top + v * bounds.height;
    final trail = Rect.fromLTRB(bounds.left, y - 55, bounds.right, y + 8);
    const mint = Color(0xff74ffbc);
    canvas.drawRect(
      trail,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            mint.withValues(alpha: .45 * opacity),
            Colors.transparent,
          ],
          stops: const [0, .87, 1],
        ).createShader(trail),
    );
    canvas.drawLine(
      Offset(bounds.left, y),
      Offset(bounds.right, y),
      paint..color = Colors.white.withValues(alpha: opacity),
    );
    for (final x in [bounds.left + 4, bounds.right - 4]) {
      canvas.drawCircle(
        Offset(x, y),
        3,
        Paint()..color = mint.withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_FocusSweep old) =>
      old.phase != phase || old.analyzing != analyzing;
}

import 'kitchen_icon.dart';

import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/tutorial/tutorial_steps.dart';
import '../colors.dart';
import '../motion.dart';
import '../theme.dart';
import 'sprout_frost.dart';

class SproutGlassNav extends StatefulWidget {
  final int currentIndex;
  final ValueNotifier<bool>? isCollapsed;
  final ValueChanged<int> onIndexChanged;
  final VoidCallback onScanTap;
  final Widget? accessory;
  const SproutGlassNav({
    super.key,
    required this.currentIndex,
    required this.onIndexChanged,
    required this.onScanTap,
    this.isCollapsed,
    this.accessory,
  });
  @override
  State<SproutGlassNav> createState() => _GlassState();
}

class _GlassState extends State<SproutGlassNav>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  static const tabs = [
    (0, 'Home', KitchenSymbol.home),
    (1, 'Explore', KitchenSymbol.bowl),
    (3, 'Saved', KitchenSymbol.cookbook),
    (4, 'Profile', KitchenSymbol.chef),
  ];
  bool get collapsed => widget.isCollapsed?.value ?? false;
  double lastFade = 1, startFade = 1;
  double startWidth = 1, startLift = 1;
  bool reducing = false;
  double get width => lerpDouble(
    startWidth,
    collapsed ? 0 : 1,
    (collapsed
            ? const Interval(0, .85, curve: Curves.easeOutCubic)
            : const Interval(.15, 1, curve: Curves.easeOutCubic))
        .transform(_motion.value),
  )!;
  double get lift => lerpDouble(
    startLift,
    collapsed ? 0 : 1,
    (collapsed
            ? const Interval(.15, 1, curve: Curves.easeOutCubic)
            : const Interval(0, .75, curve: Curves.easeOutCubic))
        .transform(_motion.value),
  )!;

  void change() {
    // Capture the last painted position even if the user reverses mid-transition.
    startFade = lastFade;
    startWidth = lastWidth;
    startLift = lastLift;
    if (reducing) {
      _motion.value = 1;
    } else {
      _motion.forward(from: 0);
    }
  }

  double lastWidth = 1, lastLift = 1;
  @override
  void initState() {
    super.initState();
    widget.isCollapsed?.addListener(change);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reducing = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(SproutGlassNav old) {
    super.didUpdateWidget(old);
    if (old.isCollapsed != widget.isCollapsed) {
      old.isCollapsed?.removeListener(change);
      widget.isCollapsed?.addListener(change);
      change();
    }
  }

  @override
  void dispose() {
    widget.isCollapsed?.removeListener(change);
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + 12;
    final palette = context.sproutColors;
    final active = tabs.indexWhere((t) => t.$1 == widget.currentIndex);
    final selected = active < 0
        ? (2, 'Scan', KitchenSymbol.scan)
        : tabs[active];
    final duration = SproutMotion.scaled(context, SproutMotion.medium);
    Widget tab(int i) {
      final t = tabs[i];
      final on = i == active;
      Widget child = Semantics(
        button: true,
        label: '${t.$2} tab',
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onIndexChanged(t.$1),
          child: AnimatedContainer(
            duration: duration,
            constraints: const BoxConstraints(minWidth: 54, minHeight: 58),
            decoration: const BoxDecoration(color: Colors.transparent),
            child: AnimatedScale(
              scale: on ? 1.1 : 1,
              duration: duration,
              curve: SproutMotion.bounce,
              child: KitchenIcon(
                t.$3,
                filled: on,
                color: on
                    ? palette.accent
                    : palette.textPrimary.withValues(alpha: .65),
                size: 25,
              ),
            ),
          ),
        ),
      );
      if (i >= 2) {
        child = SproutShowcase(
          step: i == 2 ? MainTourSteps.saved : MainTourSteps.profile,
          child: child,
        );
      }
      return Expanded(child: child);
    }

    return SizedBox(
      height: bottom + 128,
      child: LayoutBuilder(
        builder: (context, box) {
          final full = box.maxWidth - 32;
          final row = Stack(
            alignment: Alignment.center,
            children: [
              if (active >= 0)
                AnimatedAlign(
                  alignment: Alignment(
                    (active - 1.5) * full / 2 / (full - 54),
                    0,
                  ),
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.accent.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const SizedBox(width: 54, height: 44),
                  ),
                ),
              Row(children: List.generate(4, tab)),
            ],
          );
          return AnimatedBuilder(
            animation: _motion,
            builder: (context, _) {
              lastWidth = width;
              lastLift = lift;
              final w = 58 + (full - 58) * lastWidth;
              // Keep the two touch targets disjoint, including quick direction changes.
              final y =
                  (full - w < 58 ? lastLift.clamp(58 / 70, 1.0) : lastLift) *
                  70;
              final opacity = lastFade = lerpDouble(
                startFade,
                collapsed ? 0 : 1,
                (collapsed ? const Interval(0, .35) : const Interval(.55, 1))
                    .transform(_motion.value),
              )!;
              return Stack(
                children: [
                  if (widget.accessory != null && !collapsed)
                    Positioned(
                      left: 0,
                      right: 78,
                      bottom: bottom + 70,
                      height: 58,
                      child: Opacity(opacity: opacity, child: widget.accessory),
                    ),
                  Positioned(
                    left: 16,
                    bottom: bottom,
                    width: w,
                    height: 58,
                    child: SproutFrost(
                      key: const Key('navigation-pill'),
                      radius: 999,
                      child: Stack(
                        children: [
                          Positioned(
                            left: 0,
                            top: 0,
                            width: full,
                            height: 58,
                            child: IgnorePointer(
                              ignoring: collapsed,
                              child: Opacity(opacity: opacity, child: row),
                            ),
                          ),
                          if (opacity < 1)
                            Positioned(
                              left: 0,
                              top: 0,
                              width: 58,
                              height: 58,
                              child: Opacity(
                                opacity: 1 - opacity,
                                child: Semantics(
                                  button: true,
                                  label: 'Show tabs, ${selected.$2}',
                                  child: Tooltip(
                                    message: 'Show tabs',
                                    excludeFromSemantics: true,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        widget.isCollapsed?.value = false;
                                      },
                                      child: KitchenIcon(
                                        selected.$3,
                                        filled: true,
                                        color: palette.accent,
                                        size: 27,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 16,
                    bottom: bottom + y,
                    height: 58,
                    width: 58,
                    child: Semantics(
                      label: 'Scan tab',
                      button: true,
                      selected: active < 0,
                      child: Material(
                        key: const Key('scan-fab'),
                        color: SproutColors.butter,
                        shape: const CircleBorder(),
                        shadowColor: const Color(0x665e4404),
                        elevation: 6,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: widget.onScanTap,
                          child: const KitchenIcon(
                            KitchenSymbol.scan,
                            filled: true,
                            size: 28,
                            color: SproutColors.forestGreen,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

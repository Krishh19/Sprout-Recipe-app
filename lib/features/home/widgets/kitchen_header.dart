import '../../../design/components/sprout_frost.dart';

import 'dart:async';
import 'dart:math' as math;

import '../../../design/components/living_sprout.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/tutorial/tutorial_manager.dart';
import '../../../core/tutorial/tutorial_steps.dart';
import '../../../design/colors.dart';
import '../../../design/components/sprout_illustration.dart';
import '../../../design/motion.dart';
import '../../../design/sprout_assets.dart';
import '../../../design/theme.dart';
import '../../../design/typography.dart';

class KitchenHeader extends ConsumerStatefulWidget {
  final VoidCallback? scan, explore;
  final VoidCallback shop;
  final bool busy, perfect;
  final int ingredients;
  const KitchenHeader({
    super.key,
    required this.scan,
    required this.explore,
    required this.shop,
    this.busy = false,
    this.perfect = false,
    this.ingredients = 0,
  });

  @override
  ConsumerState<KitchenHeader> createState() => _KitchenHeaderState();
}

class _KitchenHeaderState extends ConsumerState<KitchenHeader>
    with WidgetsBindingObserver {
  int hour = DateTime.now().hour;
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
  }

  void refresh() {
    final next = DateTime.now().hour;
    if (next != hour) setState(() => hour = next);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sleepy = hour >= 22 || hour < 5;
    final scene = widget.busy
        ? SproutAssets.mascotCooking
        : widget.perfect
        ? SproutAssets.mascotSuccess
        : widget.ingredients > 0
        ? SproutAssets.mascotThinking
        : SproutAssets.mascotWave;
    final scroll = Scrollable.maybeOf(context)?.position;
    final ink = context.sproutColors.textPrimary;
    final compact =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 19;
    return SproutFadeSlideIn(
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 16, 18),
        decoration: BoxDecoration(
          color: SproutTint.mango.of(context),
          boxShadow: const [
            BoxShadow(
              color: Color(0x24A86C10),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
            BoxShadow(color: Color(0x33D29320), offset: Offset(0, 2)),
          ],
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(38),
          ),
        ),
        child: CustomPaint(
          painter: const _Speckles(),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _Greeting(hour),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.sproutColors.surface.withValues(
                          alpha: .48,
                        ),
                        borderRadius: BorderRadius.circular(32),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SproutShowcase(
                            step: MainTourSteps.search,
                            child: IconButton(
                              tooltip: 'Search recipes',
                              onPressed: widget.explore,
                              icon: Icon(
                                Icons.search_rounded,
                                color: ink,
                                size: 27,
                              ),
                            ),
                          ),
                          Builder(
                            builder: (anchor) => IconButton(
                              tooltip: 'Kitchen menu',
                              icon: Icon(Icons.menu_rounded, color: ink),
                              onPressed: () async {
                                final box =
                                    anchor.findRenderObject()! as RenderBox;
                                final pos = box.localToGlobal(
                                  Offset(0, box.size.height),
                                );
                                final action = await showGeneralDialog<String>(
                                  context: context,
                                  barrierDismissible: true,
                                  barrierLabel: 'Close kitchen menu',
                                  barrierColor: Colors.black12,
                                  transitionDuration: Duration(
                                    milliseconds:
                                        MediaQuery.disableAnimationsOf(context)
                                        ? 0
                                        : 190,
                                  ),
                                  transitionBuilder:
                                      (_, animation, secondary, child) =>
                                          FadeTransition(
                                            opacity: animation,
                                            child: ScaleTransition(
                                              alignment: Alignment.topRight,
                                              scale: Tween(
                                                begin: .9,
                                                end: 1.0,
                                              ).animate(animation),
                                              child: child,
                                            ),
                                          ),
                                  pageBuilder: (ctx, _, _) {
                                    Widget item(
                                      String id,
                                      String name,
                                      IconData icon,
                                      Color tint,
                                    ) => ListTile(
                                      onTap: () => Navigator.pop(ctx, id),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                      leading: CircleAvatar(
                                        radius: 19,
                                        backgroundColor: tint,
                                        child: Icon(
                                          icon,
                                          size: 21,
                                          color: SproutColors.forestGreen,
                                        ),
                                      ),
                                      title: Text(
                                        name,
                                        style: SproutTypography.bodyBold(),
                                      ),
                                      trailing: const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                      ),
                                    );
                                    return Padding(
                                      padding: EdgeInsets.only(
                                        top: math.max(8, pos.dy + 8),
                                        right: 18,
                                        left: 18,
                                      ),
                                      child: Align(
                                        alignment: Alignment.topRight,
                                        child: SizedBox(
                                          width: 242,
                                          child: SproutFrost(
                                            child: SingleChildScrollView(
                                              padding: const EdgeInsets.all(6),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  item(
                                                    'shop',
                                                    'Shopping list',
                                                    Icons
                                                        .shopping_basket_outlined,
                                                    SproutColors.butter,
                                                  ),
                                                  const Divider(
                                                    indent: 62,
                                                    endIndent: 14,
                                                    height: 1,
                                                  ),
                                                  item(
                                                    'tour',
                                                    'Take a tour',
                                                    Icons.explore_outlined,
                                                    const Color(0xffbce6cf),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );
                                if (!context.mounted) return;
                                if (action == 'shop') widget.shop();
                                if (action == 'tour') {
                                  ref
                                      .read(tutorialManagerProvider)
                                      .startMainTour(context, force: true);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'What are we cooking today?',
                            style: SproutTypography.display(color: ink)
                                .copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: compact ? 26 : 29,
                                  height: 1.06,
                                ),
                          ),
                          if (!compact) ...[
                            const SizedBox(height: 18),
                            _scan(),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          bottom: 1,
                          child: Container(
                            width: 80,
                            height: 13,
                            decoration: BoxDecoration(
                              color: ink.withValues(alpha: .10),
                              borderRadius: BorderRadius.circular(50),
                            ),
                          ),
                        ),
                        AnimatedBuilder(
                          animation: scroll ?? kAlwaysCompleteAnimation,
                          child: AnimatedSwitcher(
                            duration: SproutMotion.scaled(
                              context,
                              SproutMotion.medium,
                            ),
                            child: widget.perfect && !widget.busy
                                ? SproutCelebration(
                                    key: ValueKey(scene),
                                    child: LivingSprout(
                                      scene,
                                      size: compact ? 96 : 126,
                                    ),
                                  )
                                : LivingSprout(
                                    scene,
                                    key: ValueKey(scene),
                                    size: compact ? 96 : 126,
                                    sleepy:
                                        sleepy &&
                                        scene == SproutAssets.mascotWave,
                                  ),
                          ),
                          builder: (_, child) => Transform.translate(
                            offset: Offset(
                              0,
                              MediaQuery.disableAnimationsOf(context)
                                  ? 0
                                  : ((scroll?.pixels ?? 0) * .12)
                                        .clamp(-8, 14)
                                        .toDouble(),
                            ),
                            child: child,
                          ),
                        ),
                        Positioned(
                          left: 0,
                          top: 50,
                          child: Image.asset(
                            SproutAssets.starSparkle,
                            width: 19,
                          ),
                        ),
                        Positioned(
                          right: 4,
                          bottom: 14,
                          child: Image.asset(
                            SproutAssets.starSparkle,
                            width: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (compact) ...[
                  const SizedBox(height: 12),
                  Align(alignment: Alignment.centerLeft, child: _scan()),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _scan() => SproutShowcase(
    step: MainTourSteps.scanner,
    child: FilledButton.icon(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        elevation: 1,
        backgroundColor: SproutColors.forestGreen,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        textStyle: const TextStyle(
          fontFamily: 'Karla',
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
      onPressed: widget.scan,
      icon: const Icon(Icons.center_focus_strong_rounded, size: 19),
      label: const Text('Scan your ingredients'),
    ),
  );
}

class _Greeting extends StatelessWidget {
  final int hour;
  const _Greeting(this.hour);
  @override
  Widget build(BuildContext context) {
    final greeting = hour < 12
        ? 'Good morning 👋'
        : hour < 17
        ? 'Good afternoon 👋'
        : 'Good evening 👋';
    final (symbol, color) = switch (hour) {
      < 5 || >= 19 => (Icons.nightlight_round, const Color(0xff6963a2)),
      < 9 => (Icons.wb_twilight_rounded, const Color(0xffce6429)),
      < 17 => (Icons.wb_sunny_rounded, const Color(0xffcd6909)),
      _ => (Icons.wb_twilight_rounded, const Color(0xffb75042)),
    };
    return AnimatedSwitcher(
      duration: SproutMotion.scaled(context, SproutMotion.medium),
      child: TweenAnimationBuilder<double>(
        key: ValueKey((greeting, symbol)),
        tween: Tween(begin: 0, end: 1),
        duration: SproutMotion.scaled(
          context,
          const Duration(milliseconds: 550),
        ),
        curve: Curves.easeOutCubic,
        builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - v)),
            child: child,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              duration: SproutMotion.scaled(context, SproutMotion.reveal),
              curve: SproutMotion.bounce,
              tween: Tween(begin: -.7, end: 0),
              builder: (_, v, child) =>
                  Transform.rotate(angle: v, child: child),
              child: Icon(
                symbol,
                size: 20,
                color: Theme.of(context).brightness == Brightness.dark
                    ? SproutColors.butter
                    : color,
              ),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                greeting,
                style:
                    SproutTypography.bodyBold(
                      color: context.sproutColors.textPrimary,
                    ).copyWith(
                      fontFamilyFallback: const [
                        'Segoe UI Emoji',
                        'Noto Color Emoji',
                        'Apple Color Emoji',
                      ],
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Speckles extends CustomPainter {
  const _Speckles();
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(29);
    final ink = Paint()..color = const Color(0x17885818);
    for (int i = 0; i < 220; i++) {
      canvas.drawCircle(
        Offset(
          random.nextDouble() * size.width,
          random.nextDouble() * size.height,
        ),
        random.nextDouble() * 1.3,
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_Speckles old) => false;
}

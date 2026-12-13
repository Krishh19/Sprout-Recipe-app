import '../../design/components/sprout_illustration.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/dietary_restrictions.dart';
import '../../design/colors.dart';
import '../../design/motion.dart';
import '../../design/sprout_assets.dart';
import '../../design/typography.dart';
import '../../providers/app_providers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  final VoidCallback onComplete;

  const OnboardingScreen({super.key, required this.onComplete});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _slides = [
    (
      image: SproutAssets.onboardingWelcome,
      title: 'Start with what you have.',
      description:
          'Find dinner ideas from the ingredients already in your kitchen.',
    ),
    (
      image: SproutAssets.onboardingIngredients,
      title: 'Scan your groceries.',
      description: 'Take a photo or scan a receipt. Review the items before adding them to your pantry.',
    ),
    (
      image: SproutAssets.onboardingBetterCooking,
      title: 'Cook one step at a time.',
      description: 'Follow the instructions, listen hands-free, and set timers as you go.',
    ),
  ];
  static const _diets = ['Vegetarian', 'Vegan', 'Eggitarian', 'Non-veg'];
  static const _goals = ['Quick 20-min meals', 'One-pot meals', 'High protein'];
  static const _lastPage = 3;

  final _pages = PageController();
  final _choices = <String>{};
  int _step = 0;
  bool _finishing = false;
  bool _edited = false;

  @override
  void initState() {
    super.initState();
    _restoreChoices();
  }

  Future<void> _restoreChoices() async {
    try {
      final preferences = await ref
          .read(preferencesProvider.notifier)
          .readSaved();
      if (mounted && !_edited) {
        setState(() => _choices.addAll(preferences));
      }
    } catch (_) {
      // The setup can still start with an empty selection.
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish({required bool saveChoices}) async {
    if (_finishing) return;
    setState(() => _finishing = true);
    HapticFeedback.selectionClick();
    try {
      if (saveChoices) {
        await ref.read(preferencesProvider.notifier).replace(_choices);
      }
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool('sprout_has_completed_onboarding', true)) {
        throw StateError('Could not save onboarding');
      }
      if (mounted) widget.onComplete();
    } catch (_) {
      if (!mounted) return;
      setState(() => _finishing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save your setup. Try again.')),
      );
    }
  }

  void _goTo(int page) {
    if (!_pages.hasClients || _finishing) return;
    final duration = SproutMotion.scaled(context, SproutMotion.medium);
    HapticFeedback.selectionClick();
    if (duration == Duration.zero) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: duration,
        curve: SproutMotion.emphasized,
      );
    }
  }

  void _changeChoice(VoidCallback change) {
    _edited = true;
    HapticFeedback.selectionClick();
    setState(change);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final canvas = [
      dark ? SproutColors.nightSurface : SproutColors.warmPaper,
      SproutTint.mint.of(context),
      SproutTint.peach.of(context),
      SproutTint.sky.of(context),
    ][_step];
    final ink = dark ? SproutColors.nightPrimaryInk : SproutColors.forestGreen;
    final secondary = dark
        ? SproutColors.nightSecondaryInk
        : SproutColors.textSecondary;
    final accent = Theme.of(context).colorScheme.primary;
    return Scaffold(
      backgroundColor: canvas,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 940),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 6, 14, 4),
                  child: Row(
                    children: [
                      _BrandMark(size: 32, dark: dark),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'sprout',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: TextScaler.noScaling,
                          style: SproutTypography.h3(color: ink),
                        ),
                      ),
                      TextButton(
                        key: const Key('onboarding_skip_button'),
                        onPressed: _finishing
                            ? null
                            : () => _finish(saveChoices: false),
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    onPageChanged: (index) => setState(() => _step = index),
                    physics: _finishing
                        ? const NeverScrollableScrollPhysics()
                        : null,
                    itemCount: _lastPage + 1,
                    itemBuilder: (context, index) => index == _lastPage
                        ? _preferences(ink, secondary)
                        : _intro(context, _slides[index], ink, secondary),
                  ),
                ),
                _dock(context, canvas, ink, accent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _intro(
    BuildContext context,
    ({String image, String title, String description}) slide,
    Color ink,
    Color secondary,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth >= 680 &&
            MediaQuery.textScalerOf(context).scale(16) < 22;
        final illustration = SproutFadeSlideIn(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Image.asset(
              slide.image,
              width: double.infinity,
              height: (constraints.maxHeight * (wide ? .86 : .57)).clamp(
                150.0,
                340.0,
              ),
              fit: BoxFit.cover,
              alignment: const Alignment(0, -.15),
              excludeFromSemantics: true,
            ),
          ),
        );
        final copy = SproutFadeSlideIn(
          index: 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  slide.title,
                  style: SproutTypography.h1(color: ink)
                      .copyWith(fontSize: wide ? 42 : 36, height: 1.06),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                slide.description,
                style: SproutTypography.body(color: secondary)
                    .copyWith(fontSize: 16, height: 1.45),
              ),
            ],
          ),
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
          child: wide
              ? Row(
                  children: [
                    Expanded(child: illustration),
                    const SizedBox(width: 30),
                    Expanded(child: copy),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [illustration, const SizedBox(height: 22), copy],
                ),
        );
      },
    );
  }

  Widget _preferences(Color ink, Color secondary) {
    final diet = _diets.where(_choices.contains).firstOrNull;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 590),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Make it your kitchen.',
                        style: SproutTypography.h1(color: ink)
                            .copyWith(fontSize: 34, height: 1.08),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Image.asset(
                    SproutAssets.onboardingSproutCooking,
                    width: 64,
                    height: 64,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Choose what suits you. You can make changes in Profile.',
                style: SproutTypography.body(color: secondary),
              ),
              _group('Dietary pattern', [
                ChoiceChip(
                  label: const Text('No preference'),
                  selected: diet == null,
                  onSelected: (_) =>
                      _changeChoice(() => _choices.removeAll(_diets)),
                ),
                for (final item in _diets)
                  ChoiceChip(
                    label: Text(item),
                    selected: diet == item,
                    onSelected: (_) => _changeChoice(() {
                      _choices
                        ..removeAll(_diets)
                        ..add(item);
                    }),
                  ),
              ], ink),
              _group('Dietary restrictions', [
                for (final restriction in DietaryRestriction.values)
                  _filter(restriction.label),
              ], ink),
              _group('Cooking preferences', [
                for (final goal in _goals) _filter(goal),
              ], ink),
            ],
          ),
        ),
      ),
    );
  }

  Widget _group(String title, List<Widget> children, Color ink) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: SproutTypography.bodyBold(color: ink)),
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 2, children: children),
      ],
    ),
  );

  Widget _filter(String item) => FilterChip(
    label: Text(item),
    selected: _choices.contains(item),
    onSelected: (selected) => _changeChoice(() {
      if (selected) {
        _choices.add(item);
      } else {
        _choices.remove(item);
      }
    }),
  );

  Widget _dock(BuildContext context, Color canvas, Color ink, Color accent) {
    final hasBack = _step > 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: canvas,
        border: Border(top: BorderSide(color: ink.withValues(alpha: .13))),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(22, 12, 22, 10),
        child: Column(
          children: [
            Semantics(
              label: 'Step ${_step + 1} of ${_lastPage + 1}',
              child: ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var index = 0; index <= _lastPage; index++)
                      AnimatedContainer(
                        duration: SproutMotion.scaled(
                          context,
                          SproutMotion.fast,
                        ),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 5,
                        width: _step == index ? 24 : 7,
                        decoration: BoxDecoration(
                          color: _step == index
                              ? accent
                              : ink.withValues(alpha: .24),
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (hasBack) ...[
                  IconButton.outlined(
                    key: const Key('onboarding_back_button'),
                    tooltip: 'Back',
                    onPressed: _finishing ? null : () => _goTo(_step - 1),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    key: const Key('onboarding_next_button'),
                    onPressed: _finishing
                        ? null
                        : _step == _lastPage
                        ? () => _finish(saveChoices: true)
                        : () => _goTo(_step + 1),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      _step == _lastPage ? 'Open Sprout' : 'Continue',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  final double size;
  final bool dark;
  const _BrandMark({required this.size, required this.dark});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: dark ? const Color(0xFF315445) : SproutColors.forestGreen,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Image.asset(SproutAssets.launchMark, excludeFromSemantics: true),
  );
}

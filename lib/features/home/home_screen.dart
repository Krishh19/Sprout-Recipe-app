import '../../design/components/sprout_recipe_card.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tutorial/tutorial_steps.dart';
import '../../design/components/sprout_illustration.dart';
import '../../design/components/sprout_recipe_row.dart';
import '../../design/components/sprout_scaffold.dart';
import '../../design/components/sprout_resume_cook_card.dart';
import '../../design/components/sprout_shimmer.dart';
import '../../design/motion.dart';
import '../../design/sprout_assets.dart';
import '../../design/theme.dart';
import '../../design/typography.dart';
import '../../models/pantry_item.dart';
import '../../models/recipe.dart';
import '../../providers/app_providers.dart';
import '../cooking/cooking_screen.dart';
import '../pantry/pantry_screen.dart';
import '../recipes/recipe_detail_screen.dart';
import '../scanner/widgets/pantry_staples_sheet.dart';
import '../shopping/shopping_list_screen.dart';
import 'widgets/ingredient_picker.dart';
import 'widgets/kitchen_header.dart';
import 'widgets/sprout_weekly_planner_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final ValueChanged<String>? onSearchTriggered;
  final VoidCallback? onExploreTriggered;
  final VoidCallback? onScanTriggered;
  const HomeScreen({
    super.key,
    this.onSearchTriggered,
    this.onExploreTriggered,
    this.onScanTriggered,
  });
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _quick = false;
  int _limit = 4;
  int _quickLimit = 3;

  void _pantry() => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PantryScreen(onFindRecipes: widget.onSearchTriggered),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final palette = context.sproutColors;
    final scan = ref.watch(scannerProvider);
    final hasItems = scan.detectedIngredients.isNotEmpty;
    final saved =
        ref.watch(savedRecipesProvider).value?.map((r) => r.id).toSet() ??
        <String>{};
    final session = ref.watch(cookSessionProvider).value;
    final urgent =
        ref
            .watch(pantryItemsProvider)
            .value
            ?.where((item) => item.freshness != PantryFreshness.fresh)
            .toList() ??
        [];
    final quick = ref.watch(quickRecipesProvider);
    final trending = ref.watch(trendingRecipesProvider);
    final day = ref.watch(kitchenDayProvider);
    final candidates = [...(trending.value ?? const <Recipe>[])];
    final offset = candidates.isEmpty
        ? 0
        : DateTime.utc(
                day.year,
                day.month,
                day.day,
              ).difference(DateTime.utc(2025)).inDays.abs() %
              candidates.length;
    final picks = [
      ...candidates.skip(offset),
      ...candidates.take(offset),
    ].take(4).toList();
    final fast = (quick.value ?? const <Recipe>[])
        .where((r) => r.totalTimeMins > 0 && r.totalTimeMins <= 30)
        .toList();
    final results = scan.matchedRecipes
        .where((r) => !_quick || r.totalTimeMins <= 30)
        .toList();
    final busy = scan.isMatching;
    final staples = ref.watch(pantryStaplesProvider).value;
    final duration = SproutMotion.scaled(context, SproutMotion.medium);
    return SproutScaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + 100,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KitchenHeader(
                    busy: busy && hasItems,
                    ingredients: scan.detectedIngredients.length,
                    perfect:
                        hasItems &&
                        results.any((r) => r.matchPercentage >= 100),
                    scan: widget.onScanTriggered,
                    explore: widget.onExploreTriggered,
                    shop: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ShoppingListScreen(),
                      ),
                    ),
                  ),
                  if (session != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: SproutResumeCookCard(
                        session: session,
                        onDismiss: () =>
                            ref.read(cookSessionProvider.notifier).clear(),
                        onResume: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CookingScreen(
                              recipe: session.recipe,
                              session: session,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  SproutFadeSlideIn(
                    index: 1,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 12, 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'What’s on hand?',
                                  style: SproutTypography.h3(
                                    color: palette.textPrimary,
                                  ).copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              TextButton(
                                onPressed: _pantry,
                                child: const Text('Your pantry'),
                              ),
                            ],
                          ),
                        ),
                        SproutShowcase(
                          step: MainTourSteps.pantry,
                          child: const IngredientPicker(),
                        ),
                        if (urgent.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 8,
                            ),
                            child: Material(
                              color: SproutTint.peach.of(context),
                              borderRadius: BorderRadius.circular(18),
                              child: ListTile(
                                onTap: _pantry,
                                leading: const Icon(Icons.event_outlined),
                                title: Text(
                                  'Check pantry dates',
                                  style: SproutTypography.smallBold(
                                    color: palette.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  urgent.map((e) => e.name).join(', '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasItems) ...[
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Pantry matches',
                                  style: SproutTypography.h2(
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    PantryStaplesSheet.show(context),
                                child: Text(
                                  staples?.isEnabled == true
                                      ? 'Staples on'
                                      : 'Staples off',
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              FilterChip(
                                label: const Text('Ready now'),
                                selected: scan.only100PercentMatch,
                                onSelected: (_) => ref
                                    .read(scannerProvider.notifier)
                                    .toggle100PercentMatch(),
                              ),
                              FilterChip(
                                label: const Text('≤ 30 min'),
                                selected: _quick,
                                onSelected: (value) =>
                                    setState(() => _quick = value),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          AnimatedSwitcher(
                            duration: duration,
                            layoutBuilder: (child, previous) => Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                for (final outgoing in previous)
                                  HeroMode(
                                    enabled: false,
                                    child: IgnorePointer(child: outgoing),
                                  ),
                                ?child,
                              ],
                            ),
                            child: busy
                                ? const SproutRecipeRowSkeleton()
                                : results.isEmpty
                                ? SproutPageTitle(
                                    title: 'No matches yet',
                                    tint: SproutTint.sky,
                                    asset: SproutAssets.mascotThinking,
                                    subtitle: 'Try another ingredient or change your filters.',
                                  )
                                : Column(
                                    key: ValueKey(hasItems),
                                    children: [
                                      for (final recipe in results.take(_limit))
                                        _row(
                                          recipe.copyWith(
                                            isSaved: saved.contains(recipe.id),
                                          ),
                                        ),
                                      if (results.length > _limit)
                                        _more(
                                          'More matches',
                                          () => setState(() => _limit += 6),
                                        ),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 18),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Today’s picks',
                                style: SproutTypography.h2(),
                              ),
                            ),
                            TextButton(
                              onPressed: widget.onExploreTriggered,
                              child: const Text('Explore all'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (trending.isLoading && picks.isEmpty)
                          const SproutRecipeRowSkeleton()
                        else if (picks.isEmpty)
                          Text(
                            'No picks match your preferences today.',
                            style: SproutTypography.small(),
                          )
                        else
                          SingleChildScrollView(
                            key: ValueKey(day),
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final meal in picks)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      right: 14,
                                      bottom: 12,
                                    ),
                                    child: _quickCard(
                                      meal.copyWith(
                                        isSaved: saved.contains(meal.id),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 12),
                        const SproutWeeklyPlannerCard(),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Quick meals',
                                style: SproutTypography.h2(),
                              ),
                            ),
                            Icon(
                              Icons.timer_outlined,
                              size: 16,
                              color: palette.accent,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '≤ 30 min',
                              style: SproutTypography.smallBold(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (quick.isLoading && fast.isEmpty)
                          const SproutRecipeRowSkeleton()
                        else if (fast.isEmpty)
                          Text(
                            'No quick meals match your preferences.',
                            style: SproutTypography.small(),
                          )
                        else ...[
                          for (final r in fast.take(_quickLimit))
                            HeroMode(
                              enabled: !results
                                  .take(hasItems ? _limit : 0)
                                  .any((m) => m.id == r.id),
                              child: _row(
                                r.copyWith(isSaved: saved.contains(r.id)),
                              ),
                            ),
                          if (fast.length > _quickLimit)
                            _more(
                              'More quick meals',
                              () => setState(() => _quickLimit += 4),
                            )
                          else if (_quickLimit > 3)
                            _more(
                              'Show fewer',
                              () => setState(() => _quickLimit = 3),
                              less: true,
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    );
  }

  Widget _more(String label, VoidCallback action, {bool less = false}) =>
      Center(
        child: FilledButton.tonalIcon(
          onPressed: action,
          icon: Icon(
            less ? Icons.expand_less_rounded : Icons.expand_more_rounded,
          ),
          label: Text(label),
          style: FilledButton.styleFrom(
            backgroundColor: SproutTint.mint.of(context),
            foregroundColor: context.sproutColors.textPrimary,
          ),
        ),
      );

  Widget _quickCard(Recipe recipe) => SproutRecipeCard(
    heroTagPrefix: 'daily_pick',
    width: 218,
    imageHeight: 148,
    onTap: () => _open(recipe, heroTag: 'daily_pick_${recipe.id}'),
    onFavoriteToggle: () => _save(recipe),
    recipe: recipe,
  );
  void _open(Recipe recipe, {String? heroTag}) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => RecipeDetailScreen(recipe: recipe, heroTag: heroTag),
    ),
  );
  void _save(Recipe recipe) =>
      ref.read(savedRecipesProvider.notifier).toggleFavorite(recipe);
  Widget _row(Recipe recipe) => SproutRecipeRow(
    key: ValueKey(recipe.id),
    recipe: recipe,
    onTap: () => _open(recipe),
    onFavoriteToggle: () => _save(recipe),
  );
}

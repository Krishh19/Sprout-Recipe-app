import 'widgets/seed_refresh.dart';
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
    final quick = hasItems ? null : ref.watch(quickRecipesProvider);
    final results = hasItems
        ? scan.matchedRecipes
              .where((r) => !_quick || r.totalTimeMins <= 30)
              .toList()
        : quick?.value ?? <Recipe>[];
    final busy = hasItems ? scan.isMatching : quick!.isLoading;
    final staples = ref.watch(pantryStaplesProvider).value;
    final duration = SproutMotion.scaled(context, SproutMotion.medium);
    return SproutScaffold(
      backgroundColor: Colors.transparent,
      body: SeedRefresh(
        onRefresh: () async {
          ref.invalidate(pantryItemsProvider);
          if (hasItems) {
            await ref.read(scannerProvider.notifier).findMatches();
          } else {
            ref.invalidate(quickRecipesProvider);
            await ref.read(quickRecipesProvider.future);
          }
        },
        child: SingleChildScrollView(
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
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                hasItems ? 'Pantry matches' : 'Quick meals',
                                style: SproutTypography.h2(
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            if (!hasItems)
                              TextButton(
                                onPressed: widget.onExploreTriggered,
                                child: const Text('Explore all'),
                              )
                            else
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
                        if (hasItems)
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
                                  title: hasItems
                                      ? 'No matches yet'
                                      : 'No quick meals yet',
                                  tint: SproutTint.sky,
                                  asset: SproutAssets.mascotThinking,
                                  subtitle: hasItems
                                      ? 'Try another ingredient or change your filters.'
                                      : 'Browse all recipes in Explore.',
                                )
                              : !hasItems
                              ? SingleChildScrollView(
                                  key: const ValueKey('quick'),
                                  scrollDirection: Axis.horizontal,
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (final meal in results.take(_limit))
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              right: 12,
                                            ),
                                            child: _quickCard(
                                              meal.copyWith(
                                                isSaved: saved.contains(
                                                  meal.id,
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (results.length > _limit)
                                          TextButton(
                                            onPressed: () =>
                                                setState(() => _limit += 6),
                                            child: const Text(
                                              'Show more recipes',
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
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
                                      TextButton(
                                        onPressed: () =>
                                            setState(() => _limit += 6),
                                        child: const Text('Show more recipes'),
                                      ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 12),
                        const SproutWeeklyPlannerCard(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickCard(Recipe recipe) => SproutRecipeCard(
    width: 218,
    imageHeight: 148,
    onTap: () => _open(recipe),
    onFavoriteToggle: () => _save(recipe),
    recipe: recipe,
  );
  void _open(Recipe recipe) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => RecipeDetailScreen(recipe: recipe)));
  void _save(Recipe recipe) =>
      ref.read(savedRecipesProvider.notifier).toggleFavorite(recipe);
  Widget _row(Recipe recipe) => SproutRecipeRow(
    key: ValueKey(recipe.id),
    recipe: recipe,
    onTap: () => _open(recipe),
    onFavoriteToggle: () => _save(recipe),
  );
}

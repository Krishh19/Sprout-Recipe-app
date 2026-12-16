import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/colors.dart';
import '../../design/components/sprout_empty_state.dart';
import '../../design/components/sprout_recipe_row.dart';
import '../../design/components/sprout_scaffold.dart';
import '../../design/sprout_assets.dart';
import '../../design/typography.dart';
import '../../models/collection.dart';
import '../../models/recipe.dart';
import '../../providers/app_providers.dart';
import '../recipes/recipe_detail_screen.dart';

class CollectionDetailScreen extends ConsumerStatefulWidget {
  final RecipeCollection collection;
  final VoidCallback? onExploreTap;

  const CollectionDetailScreen({
    super.key,
    required this.collection,
    this.onExploreTap,
  });

  @override
  ConsumerState<CollectionDetailScreen> createState() =>
      _CollectionDetailScreenState();
}

class _CollectionDetailScreenState
    extends ConsumerState<CollectionDetailScreen> {
  late Future<List<Recipe>> _recipesFuture;

  @override
  void initState() {
    super.initState();
    _loadRecipes();
  }

  void _loadRecipes() {
    setState(() {
      _recipesFuture = ref
          .read(savedRepositoryProvider)
          .fetchRecipesForCollection(widget.collection.id);
    });
  }

  Future<void> _editRecipes() async {
    try {
      final repo = ref.read(savedRepositoryProvider);
      final favorites = await ref.read(savedRecipesProvider.future);
      final current = await _recipesFuture;
      if (!mounted) return;
      final choices = {
        for (final recipe in [...current, ...favorites]) recipe.id: recipe,
      }.values.toList();
      final original = current.map((r) => r.id).toSet();
      final selected = {...original};
      final save = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: SproutColors.surface,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * .6,
              child: Column(
                children: [
                  Text('Edit collection', style: SproutTypography.h2()),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      choices.isEmpty
                          ? 'Bookmark a recipe first to add it here.'
                          : 'Choose recipes from Favorites. Removing one here keeps it in Favorites.',
                      style: SproutTypography.small(),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: choices.length,
                      itemBuilder: (_, i) {
                        final recipe = choices[i];
                        return CheckboxListTile(
                          title: Text(
                            recipe.displayTitle,
                            style: SproutTypography.bodyBold(),
                          ),
                          subtitle: Text(
                            recipe.cuisine,
                            style: SproutTypography.small(),
                          ),
                          value: selected.contains(recipe.id),
                          onChanged: (value) => update(() {
                            if (value == true) {
                              selected.add(recipe.id);
                            } else {
                              selected.remove(recipe.id);
                            }
                          }),
                        );
                      },
                    ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(choices.isEmpty ? 'Done' : 'Save changes'),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      );
      if (save != true || !mounted) return;
      for (final recipe in choices) {
        if (selected.contains(recipe.id) == original.contains(recipe.id)) {
          continue;
        }
        if (selected.contains(recipe.id)) {
          await repo.addRecipeToCollection(widget.collection.id, recipe);
        } else {
          await repo.removeRecipeFromCollection(
            widget.collection.id,
            recipe.id,
          );
        }
      }
      if (mounted) _loadRecipes();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update the collection. Try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedRecipesProvider).value;
    return SproutScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 20, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                    ),
                    color: SproutColors.primaryInk,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.collection.name,
                          style: SproutTypography.h2().copyWith(fontSize: 22),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.collection.description.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.collection.description,
                            style: SproutTypography.small(
                              color: SproutColors.secondaryInk,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Edit collection',
                    onPressed: _editRecipes,
                    icon: const Icon(Icons.playlist_add_rounded),
                  ),
                ],
              ),
            ),

            const Divider(height: 1, thickness: 1, color: Color(0x15214B38)),

            // Content Body
            Expanded(
              child: FutureBuilder<List<Recipe>>(
                future: _recipesFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          SproutColors.accent,
                        ),
                      ),
                    );
                  }

                  final recipes = snapshot.data ?? [];

                  if (recipes.isEmpty) {
                    return Center(
                      child: SproutEmptyState(
                        imageAsset: SproutAssets.emptyCollections,
                        title: 'No recipes in ${widget.collection.name}',
                        subtitle: 'Save your favorite recipes here to easily find them when you\'re ready to cook.',
                        actionLabel: 'Explore Recipes',
                        onAction: () {
                          Navigator.of(context).pop();
                          widget.onExploreTap?.call();
                        },
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                    itemCount: recipes.length,
                    itemBuilder: (context, index) {
                      final item = recipes[index];
                      final recipe = item.copyWith(
                        isSaved:
                            saved?.any((r) => r.id == item.id) ?? item.isSaved,
                      );
                      return SproutRecipeRow(
                        recipe: recipe,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  RecipeDetailScreen(recipe: recipe),
                            ),
                          );
                        },
                        onFavoriteToggle: () async {
                          await ref
                              .read(savedRecipesProvider.notifier)
                              .toggleFavorite(recipe);
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

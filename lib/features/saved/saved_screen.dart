import '../../design/components/sprout_recipe_image.dart';
import '../../models/recipe.dart';
import '../../design/components/sprout_illustration.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/colors.dart';
import '../../design/components/sprout_blur_header.dart';
import '../../design/components/sprout_bouncy_tap.dart';
import '../../design/components/sprout_button.dart';
import '../../design/components/sprout_empty_state.dart';
import '../../design/components/sprout_recipe_row.dart';
import '../../design/components/sprout_scaffold.dart';
import '../../design/components/sprout_shimmer.dart';
import '../../design/radii.dart';
import '../../design/spacing.dart';
import '../../design/sprout_assets.dart';
import '../../design/typography.dart';
import '../../providers/app_providers.dart';
import '../recipes/recipe_detail_screen.dart';
import 'collection_detail_screen.dart';

class SavedScreen extends ConsumerStatefulWidget {
  final VoidCallback? onExploreTap;

  const SavedScreen({super.key, this.onExploreTap});

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _query = '';
  final _covers = <String, Future<List<Recipe>>>{};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showCreateCollectionDialog() {
    final nameController = TextEditingController();
    final descController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SproutColors.surface,
        shape: RoundedRectangleBorder(borderRadius: SproutRadii.card),
        title: Text('New Collection', style: SproutTypography.h3()),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Collection Name (e.g. Sunday Brunch)',
                  hintStyle: SproutTypography.body(color: SproutColors.muted),
                  filled: true,
                  fillColor: SproutColors.canvas,
                  border: OutlineInputBorder(
                    borderRadius: SproutRadii.borderMd,
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                decoration: InputDecoration(
                  hintText: 'Description (optional)',
                  hintStyle: SproutTypography.body(color: SproutColors.muted),
                  filled: true,
                  fillColor: SproutColors.canvas,
                  border: OutlineInputBorder(
                    borderRadius: SproutRadii.borderMd,
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: SproutTypography.body()),
          ),
          SproutButton(
            label: 'Create',
            height: 42,
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isNotEmpty) {
                ref
                    .read(collectionsProvider.notifier)
                    .addCollection(name, descController.text.trim());
                Navigator.of(ctx).pop();
              }
            },
          ),
        ],
      ),
    ).then((_) {
      nameController.dispose();
      descController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final savedAsync = ref.watch(savedRecipesProvider);
    final collectionsAsync = ref.watch(collectionsProvider);

    return SproutScaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Saved recipes', style: SproutTypography.h1()),
                        const SizedBox(height: 4),
                        Text(
                          'Your personal cookbook',
                          style: SproutTypography.small(),
                        ),
                      ],
                    ),
                  ),
                  const SproutIllustration(
                    SproutAssets.mascotSuccess,
                    size: 64,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Find a recipe or collection',
                hintStyle: SproutTypography.small(),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: SproutColors.secondaryInk,
                ),
                filled: true,
                fillColor: SproutColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 14,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
            child: TabBar(
              controller: _tabController,
              labelPadding: EdgeInsets.zero,
              indicatorColor: SproutColors.accent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorWeight: 3,
              labelColor: SproutColors.primaryInk,
              unselectedLabelColor: SproutColors.secondaryInk,
              labelStyle: SproutTypography.smallBold(),
              dividerColor: SproutColors.border,
              tabs: [
                Tab(text: 'Favorites · ${savedAsync.value?.length ?? 0}'),
                Tab(
                  text: 'Collections · ${collectionsAsync.value?.length ?? 0}',
                ),
              ],
            ),
          ),
          // Tab View Body with progressive scroll blur & shadow
          Expanded(
            child: SproutScrollShadowWrapper(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Favorites Tab
                  savedAsync.when(
                    data: (all) {
                      final recipes = all
                          .where(
                            (r) => '${r.displayTitle} ${r.cuisine}'
                                .toLowerCase()
                                .contains(_query),
                          )
                          .toList();
                      if (recipes.isEmpty && _query.isNotEmpty) {
                        return Center(
                          child: Text(
                            'No matching recipes',
                            style: SproutTypography.bodyBold(),
                          ),
                        );
                      }
                      return recipes.isEmpty
                          ? SproutEmptyState(
                              imageAsset: SproutAssets.emptyFavourite,
                              title: 'No saved recipes yet',
                              subtitle: 'Tap the bookmark on a recipe to keep it here.',
                              actionLabel: 'Explore Recipes',
                              onAction: widget.onExploreTap,
                            )
                          : ListView.builder(
                              padding: EdgeInsets.fromLTRB(
                                20,
                                0,
                                20,
                                SproutSpacing.navClearance +
                                    MediaQuery.paddingOf(context).bottom +
                                    24,
                              ),
                              itemCount: recipes.length,
                              itemBuilder: (context, index) {
                                final recipe = recipes[index];
                                return Dismissible(
                                  key: ValueKey('saved_${recipe.id}'),
                                  direction: DismissDirection.endToStart,
                                  background: Container(
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                    ),
                                    margin: const EdgeInsets.only(bottom: 12),
                                    decoration: BoxDecoration(
                                      color: SproutColors.tomato,
                                      borderRadius: SproutRadii.card,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        Text(
                                          'Remove',
                                          style: SproutTypography.caption(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(
                                          Icons.bookmark_remove_outlined,
                                          color: Colors.white,
                                          size: 22,
                                        ),
                                      ],
                                    ),
                                  ),
                                  onDismissed: (direction) {
                                    HapticFeedback.mediumImpact();
                                    final removedRecipe = recipe;
                                    ref
                                        .read(savedRecipesProvider.notifier)
                                        .toggleFavorite(removedRecipe);
                                    ScaffoldMessenger.of(context)
                                        .clearSnackBars();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Removed "${removedRecipe.title}" from saved',
                                        ),
                                        action: SnackBarAction(
                                          label: 'UNDO',
                                          textColor: SproutColors.sproutGreen,
                                          onPressed: () {
                                            ref
                                                .read(
                                                  savedRecipesProvider.notifier,
                                                )
                                                .toggleFavorite(removedRecipe);
                                          },
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                  child: SproutRecipeRow(
                                    recipe: recipe,
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => RecipeDetailScreen(
                                            recipe: recipe,
                                          ),
                                        ),
                                      );
                                    },
                                    onFavoriteToggle: () {
                                      ref
                                          .read(savedRecipesProvider.notifier)
                                          .toggleFavorite(recipe);
                                    },
                                  ),
                                );
                              },
                            );
                    },
                    loading: () => ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        0,
                        20,
                        MediaQuery.viewPaddingOf(context).bottom + 152,
                      ),
                      itemCount: 5,
                      itemBuilder: (context, index) =>
                          const SproutRecipeRowSkeleton(),
                    ),
                    error: (e, _) => Center(child: Text('Error: $e')),
                  ),

                  // Collections Tab
                  collectionsAsync.when(
                    data: (all) {
                      final colls = all
                          .where(
                            (c) => '${c.name} ${c.description}'
                                .toLowerCase()
                                .contains(_query),
                          )
                          .toList();
                      return ListView.builder(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          0,
                          20,
                          MediaQuery.viewPaddingOf(context).bottom + 200,
                        ),
                        itemCount: colls.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Column(
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: FilledButton.icon(
                                    icon: const Icon(
                                      Icons.create_new_folder_outlined,
                                      size: 19,
                                    ),
                                    onPressed: _showCreateCollectionDialog,
                                    label: const Text('New collection'),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                if (colls.isEmpty)
                                  Text(
                                    _query.isEmpty
                                        ? 'Group your favorite dishes into collections.'
                                        : 'No matching collections',
                                    style: SproutTypography.small(),
                                  ),
                              ],
                            );
                          }
                          final coll = colls[index - 1];
                          final tint = [
                            SproutTint.peach,
                            SproutTint.lilac,
                            SproutTint.mint,
                            SproutTint.sky,
                          ][all.indexOf(coll) % 4];
                          return SproutBouncyTap(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => CollectionDetailScreen(
                                    collection: coll,
                                    onExploreTap: widget.onExploreTap,
                                  ),
                                ),
                              );
                              if (mounted) {
                                setState(() => _covers.remove(coll.id));
                              }
                            },
                            child: FutureBuilder<List<Recipe>>(
                              future: _covers.putIfAbsent(
                                coll.id,
                                () => ref
                                    .read(savedRepositoryProvider)
                                    .fetchRecipesForCollection(coll.id),
                              ),
                              builder: (context, snapshot) {
                                final recipes = snapshot.data;
                                final first = recipes?.firstOrNull;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 14),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: tint.of(context),
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  child: Row(
                                    children: [
                                      Transform.rotate(
                                        angle: -.06,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: SproutColors.surface,
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                          ),
                                          padding: const EdgeInsets.all(4),
                                          child: first == null
                                              ? SproutIllustration(
                                                  index.isOdd
                                                      ? SproutAssets
                                                            .mascotCooking
                                                      : SproutAssets
                                                            .mascotThinking,
                                                  size: 64,
                                                )
                                              : SproutRecipeImage(
                                                  imageUrl: first.imageUrl,
                                                  cuisine: first.cuisine,
                                                  title: first.displayTitle,
                                                  width: 64,
                                                  height: 72,
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (recipes != null)
                                              Text(
                                                recipes.length == 1
                                                    ? '1 recipe'
                                                    : '${recipes.length} recipes',
                                                style: SproutTypography.caption(
                                                  color:
                                                      SproutColors.primaryInk,
                                                ),
                                              ),
                                            Text(
                                              coll.name,
                                              style: SproutTypography.h3(),
                                            ),
                                            if (coll.description.isNotEmpty)
                                              Text(
                                                coll.description,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: SproutTypography.small(
                                                  color:
                                                      SproutColors.primaryInk,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: SproutColors.primaryInk,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      );
                    },
                    loading: () => ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        0,
                        20,
                        MediaQuery.viewPaddingOf(context).bottom + 152,
                      ),
                      itemCount: 4,
                      itemBuilder: (context, index) =>
                          const SproutRecipeRowSkeleton(),
                    ),
                    error: (e, _) => Center(child: Text('Error: $e')),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

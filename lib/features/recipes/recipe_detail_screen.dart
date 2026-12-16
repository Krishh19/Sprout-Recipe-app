import '../../design/components/kitchen_icon.dart';
import '../shopping/grocery_preview.dart';
import '../../services/kitchen_ai.dart';
import '../../design/motion.dart';
import '../../design/components/sprout_recipe_card.dart';

import '../../core/dietary_restrictions.dart';
import '../../design/components/sprout_dietary_review.dart';

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ingredient_matcher.dart';
import '../../design/colors.dart';
import '../../design/components/sprout_bouncy_tap.dart';
import '../../design/components/sprout_button.dart';
import '../../design/components/sprout_diet_badge.dart';
import '../../design/components/sprout_recipe_image.dart';
import '../../design/components/sprout_substitution_card.dart';
import '../../design/radii.dart';
import '../../design/sprout_ingredient_scaler.dart';
import '../../design/typography.dart';
import '../../models/meal_plan_item.dart';
import '../../models/nutrition_info.dart';
import '../../models/recipe.dart';
import '../../providers/app_providers.dart';
import '../../repositories/nutrition_service.dart';
import '../cooking/cooking_screen.dart';
import '../planner/meal_planner_screen.dart';
import '../shopping/shopping_list_screen.dart';
import 'widgets/recipe_share_card_sheet.dart';
import '../../services/groq_service.dart';
import '../../services/recipe_translation_service.dart';

class RecipeDetailScreen extends ConsumerStatefulWidget {
  final Recipe recipe;

  final Object? heroTag;

  const RecipeDetailScreen({super.key, required this.recipe, this.heroTag});

  @override
  ConsumerState<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends ConsumerState<RecipeDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Recipe _recipe;
  late int _servings;
  final _checked = <int>{};
  bool _showFullDescription = false;
  late bool _isSaved;
  bool _isLoadingDetails = false;
  bool _hasAddedToShoppingList = false;
  bool _addingGroceries = false;

  // Bilingual Translation State
  String _currentLanguage = 'en'; // 'en' or 'hi'
  bool _isTranslating = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _recipe = widget.recipe;
    _servings = 1;
    _isSaved = widget.recipe.isSaved;

    final isSourceHindi = RecipeTranslationService.isRecipeHindi(widget.recipe);
    _currentLanguage = isSourceHindi ? 'hi' : 'en';

    if (_recipe.ingredients.isEmpty || _recipe.instructions.isEmpty) {
      _loadFullRecipe();
    }
  }

  Future<void> _toggleLanguage() async {
    final targetLang = _currentLanguage == 'hi' ? 'en' : 'hi';
    setState(() => _isTranslating = true);
    HapticFeedback.lightImpact();
    try {
      final translated = await RecipeTranslationService().translateRecipe(
        widget.recipe,
        targetLanguage: targetLang,
      );
      if (mounted) {
        setState(() {
          _currentLanguage = targetLang;
          _recipe = translated.copyWith(
            isSaved: _isSaved,
            servings: _servings > 0 ? _servings : 1,
          );
          _isTranslating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is KitchenAiError
                  ? e.message
                  : 'Could not translate this recipe. Try again.',
            ),
          ),
        );
      }
      if (mounted) setState(() => _isTranslating = false);
    }
  }

  Future<void> _loadFullRecipe() async {
    setState(() => _isLoadingDetails = true);
    try {
      final repo = ref.read(recipeRepositoryProvider);
      final full = await repo.fetchRecipeById(_recipe.id);
      if (full != null && mounted) {
        setState(() {
          _recipe = full.copyWith(
            isSaved: _isSaved,
            servings: _servings > 0 ? _servings : 1,
          );
          _isLoadingDetails = false;
        });
      } else if (mounted) {
        setState(() => _isLoadingDetails = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingDetails = false);
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _toggleSave() async {
    HapticFeedback.selectionClick();
    setState(() {
      _isSaved = !_isSaved;
    });
    ref.read(savedRecipesProvider.notifier).toggleFavorite(_recipe);
  }

  void _showShareCardSheet() {
    HapticFeedback.lightImpact();
    RecipeShareCardSheet.show(context, recipe: _recipe);
  }

  void _showAddToPlanSheet() {
    int selectedDay = DateTime.now().weekday; // 1-7
    final hour = DateTime.now().hour;
    MealType selectedMeal = hour < 11
        ? MealType.breakfast
        : hour < 15
        ? MealType.lunch
        : hour < 18
        ? MealType.snack
        : MealType.dinner;

    const shortDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: SproutColors.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: SproutColors.sage.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Add to Meal Plan 🗓️',
                          style: SproutTypography.h3(),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Schedule "${_recipe.title}" into your weekly routine',
                      style: SproutTypography.caption(
                        color: SproutColors.secondaryInk,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Select Day:',
                      style: SproutTypography.smallBold(
                        color: SproutColors.secondaryInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: List.generate(7, (idx) {
                          final dayIdx = idx + 1;
                          final isSel = selectedDay == dayIdx;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(shortDays[idx]),
                              selected: isSel,
                              selectedColor: SproutColors.sproutGreen,
                              labelStyle: TextStyle(
                                color: isSel
                                    ? Colors.white
                                    : SproutColors.primaryInk,
                                fontWeight: FontWeight.w600,
                              ),
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setModalState(() => selectedDay = dayIdx);
                              },
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Select Meal Time:',
                      style: SproutTypography.smallBold(
                        color: SproutColors.secondaryInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: MealType.values.map((m) {
                        final isSel = selectedMeal == m;
                        return ChoiceChip(
                          avatar: Text(m.emoji),
                          label: Text(m.label),
                          selected: isSel,
                          selectedColor: SproutColors.sproutGreen,
                          labelStyle: TextStyle(
                            color: isSel
                                ? Colors.white
                                : SproutColors.primaryInk,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            setModalState(() => selectedMeal = m);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    SproutButton(
                      label: 'Save to Plan',
                      width: double.infinity,
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final nav = Navigator.of(context);
                        HapticFeedback.mediumImpact();
                        Navigator.of(ctx).pop();
                        await ref
                            .read(mealPlanProvider.notifier)
                            .addOrUpdateMeal(
                              dayOfWeek: selectedDay,
                              plannedDate: DateUtils.addDaysToDate(
                                DateTime.now(),
                                selectedDay - DateTime.now().weekday,
                              ),
                              servings: _servings,
                              mealType: selectedMeal,
                              recipe: _recipe,
                            );
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            backgroundColor: SproutColors.primaryInk,
                            content: Text(
                              'Planned for ${shortDays[selectedDay - 1]} ${selectedMeal.label}! 🗓️',
                            ),
                            action: SnackBarAction(
                              label: 'View Plan',
                              textColor: SproutColors.sproutGreen,
                              onPressed: () {
                                nav.push(
                                  MaterialPageRoute(
                                    builder: (_) => const MealPlannerScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final heroHeight = (size.height * .43).clamp(246.0, 410.0);
    final isDark =
        Theme.of(context).brightness == Brightness.dark ||
        SproutColors.isDarkMode;
    Widget glass(String hint, VoidCallback? onTap, Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: IconButton(
            tooltip: hint,
            onPressed: onTap,
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withValues(alpha: .38),
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white30),
              fixedSize: const Size.square(44),
            ),
            icon: child,
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: isDark
                    ? SproutColors.nightSkyBackgroundGradient
                    : SproutColors.lightSkyBackgroundGradient,
              ),
            ),
          ),
          CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                stretch: true,
                automaticallyImplyLeading: false,
                backgroundColor: SproutColors.surface,
                expandedHeight: heroHeight,
                toolbarHeight: 64,
                scrolledUnderElevation: 0,
                leadingWidth: 64,
                leading: Center(
                  child: glass(
                    'Back',
                    () => Navigator.maybePop(context),
                    const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                actions: [
                  glass(
                    'Switch language',
                    _isTranslating ? null : _toggleLanguage,
                    _isTranslating
                        ? const SizedBox.square(
                            dimension: 17,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _currentLanguage == 'hi' ? 'HI' : 'EN',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                  ),
                  glass(
                    'Share recipe',
                    _showShareCardSheet,
                    const Icon(Icons.share_outlined, size: 21),
                  ),
                  glass(
                    _isSaved ? 'Unsave recipe' : 'Save recipe',
                    _toggleSave,
                    AnimatedSwitcher(
                      duration: SproutMotion.scaled(
                        context,
                        SproutMotion.medium,
                      ),
                      child: KitchenIcon(
                        KitchenSymbol.cookbook,
                        filled: _isSaved,
                        key: ValueKey(_isSaved),
                        color: _isSaved ? SproutColors.butter : Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                flexibleSpace: LayoutBuilder(
                  builder: (context, box) {
                    final inset = MediaQuery.viewPaddingOf(context).top;
                    final collapsed = (1 - (box.maxHeight - inset - 64) / 100)
                        .clamp(0.0, 1.0);
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        Hero(
                          tag: widget.heroTag ?? 'recipe_image_${_recipe.id}',
                          child: SproutRecipeImage(
                            imageUrl: _recipe.imageUrl,
                            cuisine: _recipe.cuisine,
                            title: _recipe.title,
                            height: box.maxHeight,
                            width: box.maxWidth,
                            isDetail: true,
                            borderRadius: BorderRadius.zero,
                          ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black45,
                                Colors.transparent,
                                Colors.black26,
                              ],
                            ),
                          ),
                        ),
                        if (collapsed < 1)
                          Positioned(
                            bottom: -1,
                            left: 0,
                            right: 0,
                            height: 26 * (1 - collapsed),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: SproutColors.surface,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(30),
                                ),
                              ),
                            ),
                          ),
                        if (collapsed > 0)
                          ClipRect(
                            child: BackdropFilter(
                              filter: ImageFilter.blur(
                                sigmaX: collapsed * 14,
                                sigmaY: collapsed * 14,
                              ),
                              child: ColoredBox(
                                color: SproutColors.forestGreen.withValues(
                                  alpha: .72 * collapsed,
                                ),
                                child: Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    65,
                                    inset,
                                    167,
                                    0,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Opacity(
                                      opacity: collapsed,
                                      child: Text(
                                        _recipe.displayTitle,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: SproutTypography.smallBold(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              // Recipe Body Details
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    color: SproutColors.surface,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(32),
                    ),
                  ),

                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_recipe.matchPercentage > 0) ...[
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: SproutColors.accent.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            child: Text(
                              '${_recipe.matchPercentage.toInt()}% pantry match',
                              style: SproutTypography.smallBold(
                                color: SproutColors.accent,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Title
                      Text(
                        _recipe.displayTitle,
                        style: SproutTypography.h2(
                          color: isDark
                              ? SproutColors.nightPrimaryInk
                              : SproutColors.forestGreen,
                        ).copyWith(fontSize: 26, letterSpacing: -0.3),
                      ),
                      if (_recipe.subtitle != null &&
                          _recipe.subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          _recipe.subtitle!,
                          style: SproutTypography.body(
                            color: SproutColors.leaf,
                            fontWeight: FontWeight.w600,
                          ).copyWith(fontSize: 14, fontStyle: FontStyle.italic),
                        ),
                      ],
                      const SizedBox(height: 10),

                      // Meta Row: Diet, Rating, Time, Servings, Cuisine + secondary Plan button (Sections 19 & 2.3)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                SproutDietBadge(diet: _recipe.diet, size: 16),
                                if (_recipe.rating != null) ...[
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.star_rounded,
                                        color: SproutColors.butter,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        _recipe.rating!.toStringAsFixed(1),
                                        style: SproutTypography.bodyBold(),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '·',
                                    style: SproutTypography.smallBold(
                                      color: SproutColors.sage,
                                    ),
                                  ),
                                ],
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      size: 16,
                                      color: SproutColors.secondaryInk,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${_recipe.totalTimeMins} min',
                                      style: SproutTypography.body(
                                        color: SproutColors.secondaryInk,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '·',
                                  style: SproutTypography.smallBold(
                                    color: SproutColors.sage,
                                  ),
                                ),
                                Text(
                                  '$_servings ${_servings == 1 ? 'serving' : 'servings'}',
                                  style: SproutTypography.body(
                                    color: SproutColors.secondaryInk,
                                  ),
                                ),
                                if (_recipe.cuisine.trim().isNotEmpty) ...[
                                  Text(
                                    '·',
                                    style: SproutTypography.smallBold(
                                      color: SproutColors.sage,
                                    ),
                                  ),
                                  Text(
                                    _recipe.cuisine,
                                    style: SproutTypography.body(
                                      color: SproutColors.secondaryInk,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Secondary Plan button (Section 2.3)
                          SproutBouncyTap(
                            onTap: _showAddToPlanSheet,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : SproutColors.sproutGreen.withValues(
                                        alpha: 0.08,
                                      ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.30)
                                      : SproutColors.sproutGreen.withValues(
                                          alpha: 0.35,
                                        ),
                                  width: 1.2,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  KitchenIcon(
                                    KitchenSymbol.planner,
                                    size: 17,
                                    color: isDark
                                        ? const Color(0xFF68D391)
                                        : SproutColors.sproutGreen,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Plan',
                                    style: SproutTypography.caption(
                                      color: isDark
                                          ? const Color(0xFF68D391)
                                          : SproutColors.sproutGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Serving Size Adjuster
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: SproutColors.canvas,
                          borderRadius: SproutRadii.borderMd,
                          border: Border.all(
                            color: SproutColors.sage.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Servings',
                                style: SproutTypography.bodyBold(),
                              ),
                            ),
                            Row(
                              children: [
                                _buildAdjustButton(
                                  icon: Icons.remove_rounded,
                                  onTap: () {
                                    if (_servings > 1) {
                                      HapticFeedback.selectionClick();
                                      setState(() => _servings--);
                                    }
                                  },
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16.0,
                                  ),
                                  child: SproutChange(
                                    child: Text(
                                      '$_servings',
                                      key: ValueKey(_servings),
                                      style: SproutTypography.bodyBold(
                                        color: SproutColors.sproutGreen,
                                      ),
                                    ),
                                  ),
                                ),
                                _buildAdjustButton(
                                  icon: Icons.add_rounded,
                                  onTap: () {
                                    if (_servings < 24) {
                                      HapticFeedback.selectionClick();
                                      setState(() => _servings++);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_recipe.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          _recipe.description,
                          maxLines:
                              _showFullDescription ||
                                  _recipe.description.length <= 160
                              ? null
                              : 3,
                          overflow:
                              _showFullDescription ||
                                  _recipe.description.length <= 160
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                          style: SproutTypography.body(
                            color: SproutColors.secondaryInk,
                          ),
                        ),
                        if (_recipe.description.length > 160)
                          TextButton(
                            onPressed: () => setState(
                              () =>
                                  _showFullDescription = !_showFullDescription,
                            ),
                            child: Text(
                              _showFullDescription ? 'Read less' : 'Read more',
                            ),
                          ),
                      ],
                      const SizedBox(height: 24),

                      Consumer(
                        builder: (context, ref, _) {
                          final restrictions =
                              DietaryRestriction.fromPreferences(
                                ref.watch(preferencesProvider),
                              );
                          return SproutDietaryReview(
                            restrictions: restrictions,
                            findings: DietaryRestrictions.recipe(
                              _recipe,
                              restrictions,
                            ),
                          );
                        },
                      ),

                      // Tab Bar (Section 11: Lighter editorial treatment with underline)
                      Container(
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: Color(0x1F8DA399),
                              width: 1.0,
                            ),
                          ),
                        ),
                        child: TabBar(
                          controller: _tabController,
                          indicatorSize: TabBarIndicatorSize.label,
                          indicator: const UnderlineTabIndicator(
                            borderSide: BorderSide(
                              width: 2.5,
                              color: SproutColors.sproutGreen,
                            ),
                            insets: EdgeInsets.symmetric(horizontal: 8),
                          ),
                          labelColor: SproutColors.primaryInk,
                          unselectedLabelColor: SproutColors.muted,
                          labelStyle: SproutTypography.bodyBold().copyWith(
                            fontSize: 14,
                          ),
                          unselectedLabelStyle: SproutTypography.body()
                              .copyWith(fontSize: 14),
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                          ),
                          dividerColor: Colors.transparent,
                          tabs: const [
                            Tab(text: 'Ingredients'),
                            Tab(text: 'Steps'),
                            Tab(text: 'Nutrition'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Tab View Content
                      AnimatedBuilder(
                        animation: _tabController,
                        builder: (context, _) {
                          switch (_tabController.index) {
                            case 0:
                              return _buildIngredientsList();
                            case 1:
                              return _buildStepsList();
                            case 2:
                            default:
                              return _buildNutritionInfo();
                          }
                        },
                      ),
                      const SizedBox(height: 24),
                      _RelatedRecipes(recipe: widget.recipe),
                      // Generous bottom clearance to ensure content scrolls completely clear of floating cooking bar
                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ),
            ],
          ),

          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 16),
              child: Center(
                child: Material(
                  elevation: 4,
                  shadowColor: Colors.black26,
                  color: Colors.transparent,
                  shape: const StadiumBorder(),
                  child: SproutButton(
                    icon: const Icon(
                      Icons.soup_kitchen_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                    label: _currentLanguage == 'hi'
                        ? 'पकाना शुरू करें →'
                        : 'Start Cooking →',
                    onPressed: _recipe.instructions.isEmpty
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CookingScreen(
                                  recipe: _recipe,
                                  servings: _servings,
                                ),
                              ),
                            );
                          },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdjustButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return IconButton(
      tooltip: icon == Icons.add_rounded
          ? 'Increase servings'
          : 'Decrease servings',
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        backgroundColor: SproutColors.surface,
        foregroundColor: SproutColors.primaryInk,
      ),
    );
  }

  Widget _buildIngredientsList() {
    final scale = _servings / (_recipe.servings > 0 ? _recipe.servings : 1);
    final owned = ref.watch(availableIngredientsProvider);
    final missing = _recipe.ingredients
        .where(
          (line) => !owned.any(
            (item) => IngredientMatcher.isMatch(
              userItem: item,
              recipeIngredient: line,
            ),
          ),
        )
        .toList();
    final hasMissing = missing.isNotEmpty;

    if (_isLoadingDetails) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 36.0),
          child: CircularProgressIndicator(color: SproutColors.sproutGreen),
        ),
      );
    }

    if (_recipe.ingredients.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 32.0),
          child: Column(
            children: [
              const Icon(
                Icons.menu_book_rounded,
                size: 36,
                color: SproutColors.sage,
              ),
              const SizedBox(height: 8),
              Text(
                'Ingredients are being prepared for this recipe.',
                style: SproutTypography.body(color: SproutColors.secondaryInk),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Compact Actionable Shopping List Utility Card (Section 4)
        Builder(
          builder: (context) {
            final inPantryCount = _recipe.ingredients.length - missing.length;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _hasAddedToShoppingList
                    ? SproutColors.sproutGreen.withValues(alpha: 0.08)
                    : SproutColors.canvas,
                borderRadius: SproutRadii.borderMd,
                border: Border.all(
                  color: _hasAddedToShoppingList
                      ? SproutColors.sproutGreen.withValues(alpha: 0.25)
                      : SproutColors.sage.withValues(alpha: 0.3),
                  width: 1.0,
                ),
              ),
              child: Row(
                children: [
                  if (_hasAddedToShoppingList)
                    Icon(
                      Icons.check_circle_rounded,
                      color: SproutColors.accent,
                      size: 20,
                    )
                  else
                    KitchenIcon(
                      KitchenSymbol.basket,
                      color: SproutColors.accent,
                      size: 22,
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _hasAddedToShoppingList
                              ? 'Added to shopping list ✓'
                              : 'Shopping list',
                          style: SproutTypography.smallBold(
                            color: SproutColors.primaryInk,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          hasMissing
                              ? '${missing.length} needed · $inPantryCount on hand'
                              : 'Everything is on hand',
                          style: SproutTypography.caption(
                            color: SproutColors.secondaryInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!_hasAddedToShoppingList && hasMissing)
                    SproutBouncyTap(
                      onTap: _addingGroceries
                          ? null
                          : () async {
                              setState(() => _addingGroceries = true);
                              try {
                                String scaled(String line) =>
                                    SproutIngredientScaler.scale(line, scale);
                                final selected = await previewGroceries(
                                  context,
                                  all: _recipe.ingredients.map(scaled),
                                  missing: missing.map(scaled),
                                );
                                if (!mounted || selected == null) return;
                                await ref
                                    .read(shoppingListProvider.notifier)
                                    .addItems(
                                      selected,
                                      recipeTitle: _recipe.displayTitle,
                                    );
                                if (mounted) {
                                  setState(
                                    () => _hasAddedToShoppingList = missing
                                        .map(scaled)
                                        .every(selected.contains),
                                  );
                                  ScaffoldMessenger.of(
                                    this.context,
                                  ).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Added ${selected.length} to your shopping list',
                                      ),
                                    ),
                                  );
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Could not add groceries. Try again.',
                                      ),
                                    ),
                                  );
                                }
                              } finally {
                                if (mounted) {
                                  setState(() => _addingGroceries = false);
                                }
                              }
                            },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: SproutColors.sproutGreen,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _addingGroceries ? 'Adding…' : '+ Add missing',
                          style: SproutTypography.caption(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  else
                    SproutBouncyTap(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ShoppingListScreen(),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Text(
                          'View list →',
                          style: SproutTypography.caption(
                            color: SproutColors.sproutGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),

        Row(
          children: [
            Expanded(
              child: Text(
                '${_checked.length} of ${_recipe.ingredients.length} gathered',
                style: SproutTypography.smallBold(),
              ),
            ),
            TextButton(
              onPressed: _checked.isEmpty
                  ? null
                  : () => setState(_checked.clear),
              child: const Text('Reset'),
            ),
          ],
        ),
        // Ingredients split by pantry availability: You have / You're missing
        ..._buildSplitIngredients(missing, scale),

        const SizedBox(height: 16),

        // AI-Powered Pantry Substitution Assistant Card (Gemini 3.6 Flash)
        SproutSubstitutionCard(
          missingIngredients: missing,
          recipeTitle: _recipe.title,
        ),
      ],
    );
  }

  List<Widget> _buildSplitIngredients(List<String> missing, double scale) {
    final widgets = <Widget>[];
    for (final isMissing in [false, true]) {
      final indices = [
        for (final (i, line) in _recipe.ingredients.indexed)
          if (missing.contains(line) == isMissing) i,
      ];
      if (indices.isEmpty) continue;
      widgets.add(
        _buildIngredientGroupHeader(
          icon: isMissing
              ? Icons.shopping_basket_outlined
              : Icons.check_circle_rounded,
          color: isMissing ? SproutColors.tomato : SproutColors.accent,
          title: isMissing
              ? 'You need (${indices.length})'
              : 'You have (${indices.length})',
        ),
      );
      for (final i in indices) {
        widgets.add(_buildIngredientRow(i, isMissing, scale));
      }
    }
    return widgets;
  }

  Widget _buildIngredientGroupHeader({
    required IconData icon,
    required Color color,
    required String title,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(title, style: SproutTypography.smallBold(color: color)),
        ],
      ),
    );
  }

  Widget _buildIngredientRow(int index, bool missing, double scale) {
    final checked = _checked.contains(index);
    final label = SproutIngredientScaler.scale(
      _recipe.ingredients[index],
      scale,
    );
    void toggle() {
      HapticFeedback.selectionClick();
      setState(() {
        if (checked) {
          _checked.remove(index);
        } else {
          _checked.add(index);
        }
      });
    }

    return Semantics(
      checked: checked,
      label: label,
      button: true,
      onTap: toggle,
      excludeSemantics: true,
      child: SproutBouncyTap(
        enableHaptic: false,
        onTap: toggle,
        child: AnimatedContainer(
          duration: SproutMotion.scaled(context, SproutMotion.medium),
          margin: const EdgeInsets.only(bottom: 7),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          decoration: BoxDecoration(
            color: checked
                ? SproutColors.accent.withValues(alpha: .11)
                : SproutColors.canvas,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: SproutMotion.scaled(context, SproutMotion.medium),
                transitionBuilder: (child, a) =>
                    ScaleTransition(scale: a, child: child),
                child: Icon(
                  checked ? Icons.check_circle_rounded : Icons.circle_outlined,
                  key: ValueKey(checked),
                  size: 22,
                  color: checked
                      ? SproutColors.accent
                      : SproutColors.secondaryInk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SproutChange(
                    child: Text(
                      label,
                      key: ValueKey(label),
                      style:
                          SproutTypography.body(
                            color: checked
                                ? SproutColors.secondaryInk
                                : SproutColors.primaryInk,
                            fontWeight: FontWeight.w500,
                          ).copyWith(
                            fontSize: 15,
                            decoration: checked
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                    ),
                  ),
                ),
              ),
              if (missing && !checked)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    'Missing',
                    style: SproutTypography.caption(
                      color: SproutColors.tomato,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepsList() {
    if (_isLoadingDetails) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 36.0),
          child: CircularProgressIndicator(color: SproutColors.sproutGreen),
        ),
      );
    }

    if (_recipe.instructions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 32.0),
          child: Column(
            children: [
              const Icon(
                Icons.timer_outlined,
                size: 36,
                color: SproutColors.sage,
              ),
              const SizedBox(height: 8),
              Text(
                'Step-by-step instructions are being prepared.',
                style: SproutTypography.body(color: SproutColors.secondaryInk),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: List.generate(_recipe.instructions.length, (index) {
        final step = _recipe.instructions[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: SproutColors.sproutGreen,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    '${index + 1}',
                    style: SproutTypography.caption(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  step,
                  style: SproutTypography.body().copyWith(height: 1.5),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildNutritionInfo() {
    final nutritionAsync = ref.watch(recipeNutritionProvider(_recipe));
    final scale = _servings.toDouble();

    return nutritionAsync.when(
      loading: () => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: SproutColors.canvas,
          borderRadius: SproutRadii.borderMd,
          border: Border.all(color: SproutColors.sage.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: SproutColors.sproutGreen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Calculating nutrition with Chef Sprout...',

                    style: SproutTypography.caption(
                      color: SproutColors.secondaryInk,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...List.generate(
              4,
              (_) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6.0),
                child: Container(
                  height: 16,
                  decoration: BoxDecoration(
                    color: SproutColors.sage.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      error: (_, _) {
        final fallback = NutritionService.calculateHeuristicNutrition(_recipe);
        return _buildNutritionContent(fallback, scale);
      },
      data: (info) => _buildNutritionContent(info, scale),
    );
  }

  Widget _buildNutritionContent(NutritionInfo info, double scale) {
    final cal = (info.calories * scale).round();
    final protein = (info.proteinG * scale).round();
    final carbs = (info.carbsG * scale).round();
    final fat = (info.fatG * scale).round();
    final fiber = (info.fiberG * scale).round();

    final totalMacros = (protein + carbs + fat).clamp(1, 9999);
    final pPct = (protein / totalMacros * 100).round();
    final cPct = (carbs / totalMacros * 100).round();
    final fPct = (fat / totalMacros * 100).round();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: SproutColors.canvas,
        borderRadius: SproutRadii.borderMd,
        border: Border.all(color: SproutColors.sage.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '$cal',
                    style: SproutTypography.h2(color: SproutColors.primaryInk),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'kcal',
                    style: SproutTypography.body(
                      color: SproutColors.secondaryInk,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: SproutColors.sproutGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: SproutColors.sproutGreen.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        size: 12,
                        color: SproutColors.sproutGreen,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          info.isAiEstimated
                              ? (GroqService().isAvailable
                                    ? 'Qwen 3.8'
                                    : 'AI Estimate')
                              : 'Macro Est.',
                          style: SproutTypography.caption(
                            color: SproutColors.sproutGreen,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            scale == 1.0
                ? 'Per serving (1 serving)'
                : 'Total for $_servings (${info.calories} kcal/serving)',
            style: SproutTypography.caption(color: SproutColors.secondaryInk),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 18),

          TweenAnimationBuilder<double>(
            key: ValueKey((protein, carbs, fat)),
            tween: Tween(begin: 0, end: 1),
            curve: SproutMotion.entrance,
            duration: SproutMotion.scaled(context, SproutMotion.reveal),
            builder: (_, value, child) => ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 18,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: ColoredBox(
                        color: SproutColors.sage.withValues(alpha: .18),
                      ),
                    ),
                    if (protein + carbs + fat > 0)
                      FractionallySizedBox(
                        widthFactor: value,
                        child: Row(
                          children: [
                            for (final (amount, tint) in [
                              (protein, SproutColors.sproutGreen),
                              (carbs, SproutColors.butter),
                              (fat, SproutColors.carrot),
                            ])
                              if (amount > 0)
                                Expanded(
                                  flex: amount,
                                  child: ColoredBox(
                                    color: tint,
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildMacroRow(
            'Protein',
            '${protein}g',
            '$pPct%',
            SproutColors.sproutGreen,
          ),
          const Divider(height: 16, thickness: 0.5, color: Color(0x1F8DA399)),
          _buildMacroRow(
            'Carbohydrates',
            '${carbs}g',
            '$cPct%',
            SproutColors.butter,
          ),
          const Divider(height: 16, thickness: 0.5, color: Color(0x1F8DA399)),
          _buildMacroRow('Fat', '${fat}g', '$fPct%', SproutColors.carrot),
          const Divider(height: 16, thickness: 0.5, color: Color(0x1F8DA399)),
          _buildMacroRow('Dietary Fiber', '${fiber}g', null, SproutColors.sage),

          if (info.healthNote != null && info.healthNote!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: SproutColors.sage.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.eco_rounded,
                    size: 16,
                    color: SproutColors.sproutGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      info.healthNote!,
                      style: SproutTypography.caption(
                        color: SproutColors.primaryInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMacroRow(
    String label,
    String value,
    String? percentage,
    Color dotColor,
  ) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: SproutTypography.body(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (percentage != null) ...[
                const SizedBox(width: 6),
                Text(
                  '($percentage)',
                  style: SproutTypography.caption(
                    color: SproutColors.secondaryInk,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(value, style: SproutTypography.bodyBold()),
      ],
    );
  }
}

final _relatedProvider = FutureProvider.autoDispose
    .family<List<Recipe>, Recipe>((ref, source) async {
      final repo = ref.watch(recipeRepositoryProvider);
      final candidates = await repo.searchRecipes(
        query: '',
        cuisine: source.cuisine,
        diets: [source.diet],
        pageSize: 24,
      );
      final keys = source.cleanedIngredients.toSet();
      int score(Recipe r) => r.cleanedIngredients.where(keys.contains).length;
      final choices =
          candidates
              .where((r) => r.id != source.id && r.diet == source.diet)
              .toList()
            ..sort((a, b) => score(b).compareTo(score(a)));
      return choices.take(5).toList();
    });

class _RelatedRecipes extends ConsumerWidget {
  final Recipe recipe;
  const _RelatedRecipes({required this.recipe});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final related = ref.watch(_relatedProvider(recipe)).value ?? [];
    if (related.isEmpty) return const SizedBox.shrink();
    final saved = ref.watch(savedRecipesProvider).value ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Similar recipes', style: SproutTypography.h3()),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final r in related)
                Padding(
                  padding: const EdgeInsets.only(right: 12, bottom: 10),
                  child: SproutRecipeCard(
                    recipe: r.copyWith(isSaved: saved.any((s) => s.id == r.id)),
                    heroTagPrefix: 'related',
                    width: 190,
                    imageHeight: 130,
                    onFavoriteToggle: () => ref
                        .read(savedRecipesProvider.notifier)
                        .toggleFavorite(r),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RecipeDetailScreen(
                          recipe: r.copyWith(
                            isSaved: saved.any((s) => s.id == r.id),
                          ),
                          heroTag: 'related_${r.id}',
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

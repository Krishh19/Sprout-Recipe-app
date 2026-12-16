import '../../design/components/kitchen_icon.dart';
import '../shopping/grocery_preview.dart';
import '../../design/components/sprout_illustration.dart';
import '../../design/sprout_assets.dart';
import '../../design/motion.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/colors.dart';
import '../../design/components/sprout_bouncy_tap.dart';
import '../../design/components/sprout_diet_badge.dart';

import '../../design/components/sprout_recipe_image.dart';
import '../../design/components/sprout_scaffold.dart';
import '../../design/radii.dart';
import '../../design/typography.dart';
import '../../models/meal_plan_item.dart';
import '../../models/recipe.dart';
import '../../providers/app_providers.dart';
import '../cooking/cooking_screen.dart';
import '../recipes/recipe_detail_screen.dart';
import '../shopping/shopping_list_screen.dart';
import 'widgets/recipe_picker_sheet.dart';

class MealPlannerScreen extends ConsumerStatefulWidget {
  final DateTime? initialDate;
  const MealPlannerScreen({super.key, this.initialDate});

  @override
  ConsumerState<MealPlannerScreen> createState() => _MealPlannerScreenState();
}

class _MealPlannerScreenState extends ConsumerState<MealPlannerScreen> {
  late DateTime _week;
  late int _selectedDay; // 1 = Monday, 7 = Sunday

  static const List<String> _dayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> _shortDays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _shortMonthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  void initState() {
    super.initState();
    final date = widget.initialDate ?? DateTime.now();
    _week = MealPlanItem.weekStart(date);
    _selectedDay = date.weekday; // 1-7
  }

  DateTime _getDateForDay(int dayOfWeek) =>
      DateTime(_week.year, _week.month, _week.day + dayOfWeek - 1);

  void _changeWeek(int delta) {
    setState(() => _week = _getDateForDay(1 + delta * 7));
  }

  String _getMonthRangeLabel() {
    final monday = _getDateForDay(1);
    final sunday = _getDateForDay(7);
    if (monday.month == sunday.month) {
      return '${_monthNames[monday.month - 1].toUpperCase()} ${monday.year}';
    } else {
      return '${_shortMonthNames[monday.month - 1].toUpperCase()} – ${_shortMonthNames[sunday.month - 1].toUpperCase()} ${sunday.year}';
    }
  }

  Future<void> _exportToGrocery({bool wholeWeek = false}) async {
    HapticFeedback.mediumImpact();
    final plan = ref.read(mealPlanProvider.notifier);
    final day = wholeWeek ? null : _selectedDay;
    final missing = await plan.groceryIngredients(forDay: day, week: _week);
    final all = await plan.groceryIngredients(
      forDay: day,
      week: _week,
      includeOwned: true,
    );
    if (!mounted) return;
    final confirmed = await previewGroceries(
      context,
      all: all,
      missing: missing,
    );
    if (!mounted || confirmed == null) return;
    await ref
        .read(shoppingListProvider.notifier)
        .addItems(confirmed, recipeTitle: 'Meal plan');
    final count = confirmed.length;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: SproutColors.primaryInk,
        content: Text('Added $count ingredients to your grocery list.'),
        action: SnackBarAction(
          label: 'View List',
          textColor: SproutColors.sproutGreen,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ShoppingListScreen()),
            );
          },
        ),
      ),
    );
  }

  Future<void> _pickAndAssignMeal(MealType type) async {
    HapticFeedback.lightImpact();
    final picked = await RecipePickerSheet.show(
      context,
      title: 'Choose ${type.label}',
    );

    if (picked != null && mounted) {
      HapticFeedback.selectionClick();
      await ref
          .read(mealPlanProvider.notifier)
          .addOrUpdateMeal(
            dayOfWeek: _selectedDay,
            plannedDate: _getDateForDay(_selectedDay),
            servings: picked.servings,
            mealType: type,
            recipe: picked,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mealPlan = (ref.watch(mealPlanProvider).value ?? [])
        .where((item) => MealPlanItem.weekStart(item.date) == _week)
        .toList();
    final dayMeals = mealPlan
        .where((m) => m.dayOfWeek == _selectedDay)
        .toList();

    return SproutScaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top App Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const BackButton(),
                  const Expanded(
                    child: Text(
                      'Meal Planner',
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontWeight: FontWeight.w800,
                        fontSize: 23,
                      ),
                    ),
                  ),
                  const SproutIllustration(SproutAssets.mascotIdle, size: 54),
                  PopupMenuButton<String>(
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: SproutColors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: SproutColors.sage.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Icon(Icons.more_vert_rounded, size: 20),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: SproutRadii.card,
                    ),
                    onSelected: (val) {
                      if (val == 'export_week') {
                        _exportToGrocery(wholeWeek: true);
                      } else if (val == 'clear_day') {
                        for (final m in dayMeals) {
                          ref.read(mealPlanProvider.notifier).removeMeal(m.id);
                        }
                      } else if (val == 'clear_week') {
                        ref
                            .read(mealPlanProvider.notifier)
                            .clearWeek(week: _week);
                      }
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'export_week',
                        child: Row(
                          children: [
                            Icon(
                              Icons.shopping_cart_checkout_rounded,
                              size: 18,
                            ),
                            SizedBox(width: 10),
                            Text('Export Week to Grocery List'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'clear_day',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 18),
                            SizedBox(width: 10),
                            Text('Clear This Day'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'clear_week',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_sweep_rounded,
                              size: 18,
                              color: SproutColors.tomato,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Clear Whole Week',
                              style: TextStyle(color: SproutColors.tomato),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        // Month Range Header & Jump to Today
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 2, 16, 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                tooltip: 'Previous week',
                                onPressed: () => _changeWeek(-1),
                                icon: const Icon(Icons.chevron_left),
                              ),
                              Flexible(
                                child: AnimatedSwitcher(
                                  duration: SproutMotion.scaled(
                                    context,
                                    SproutMotion.medium,
                                  ),
                                  child: Text(
                                    _getMonthRangeLabel(),
                                    key: ValueKey(_week),
                                    style: SproutTypography.bodyBold(),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Next week',
                                onPressed: () => _changeWeek(1),
                                icon: const Icon(Icons.chevron_right),
                              ),
                              SproutBouncyTap(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    _week = MealPlanItem.weekStart(
                                      DateTime.now(),
                                    );
                                    _selectedDay = DateTime.now().weekday;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        DateUtils.isSameDay(
                                          _getDateForDay(_selectedDay),
                                          DateTime.now(),
                                        )
                                        ? SproutColors.forestGreen.withValues(
                                            alpha: 0.12,
                                          )
                                        : SproutColors.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color:
                                          DateUtils.isSameDay(
                                            _getDateForDay(_selectedDay),
                                            DateTime.now(),
                                          )
                                          ? SproutColors.forestGreen
                                          : SproutColors.sage.withValues(
                                              alpha: 0.3,
                                            ),
                                      width: 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: SproutColors.forestGreen,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        'Today',
                                        style: TextStyle(
                                          fontFamily: 'Karla',
                                          color: SproutColors.forestGreen,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Row(
                            children: List.generate(7, (index) {
                              final dayIndex = index + 1; // 1-7
                              final isSelected = dayIndex == _selectedDay;
                              final isToday = DateUtils.isSameDay(
                                _getDateForDay(dayIndex),
                                DateTime.now(),
                              );
                              final date = _getDateForDay(dayIndex);
                              final hasMeals = mealPlan.any(
                                (m) => m.dayOfWeek == dayIndex,
                              );

                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: Semantics(
                                    button: true,
                                    selected: isSelected,
                                    label:
                                        '${_dayNames[dayIndex - 1]}, ${date.day} ${_monthNames[date.month - 1]}'
                                        '${isToday ? ", Today" : ""}'
                                        '${hasMeals ? ", Has planned meals" : ""}',
                                    child: SproutBouncyTap(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _selectedDay = dayIndex);
                                      },
                                      child: AnimatedContainer(
                                        duration: SproutMotion.scaled(
                                          context,
                                          SproutMotion.medium,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? SproutColors.forestGreen
                                              : (isToday
                                                    ? SproutColors.forestGreen
                                                          .withValues(
                                                            alpha: 0.08,
                                                          )
                                                    : SproutColors.surface),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: isSelected
                                                ? SproutColors.forestGreen
                                                : (isToday
                                                      ? SproutColors.forestGreen
                                                            .withValues(
                                                              alpha: 0.5,
                                                            )
                                                      : SproutColors.sage
                                                            .withValues(
                                                              alpha: 0.28,
                                                            )),
                                            width: isSelected
                                                ? 1.6
                                                : (isToday ? 1.4 : 1.0),
                                          ),
                                          boxShadow: isSelected
                                              ? [
                                                  BoxShadow(
                                                    color: SproutColors
                                                        .forestGreen
                                                        .withValues(
                                                          alpha: 0.25,
                                                        ),
                                                    blurRadius: 6,
                                                    offset: const Offset(0, 2),
                                                  ),
                                                ]
                                              : null,
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                _shortDays[index].toUpperCase(),
                                                style: SproutTypography.caption(
                                                  color: isSelected
                                                      ? Colors.white
                                                      : SproutColors
                                                            .secondaryInk,
                                                  fontWeight: FontWeight.w700,
                                                ).copyWith(fontSize: 10),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            // Date number
                                            Text(
                                              '${date.day}',
                                              style: TextStyle(
                                                fontFamily: 'Karla',
                                                color: isSelected
                                                    ? Colors.white
                                                    : (isToday
                                                          ? SproutColors
                                                                .forestGreen
                                                          : SproutColors
                                                                .primaryInk),
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            // Dot indicators for Today & Planned Meals
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                if (isToday)
                                                  Container(
                                                    width: 4,
                                                    height: 4,
                                                    margin:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 1,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      color: isSelected
                                                          ? Colors.white
                                                          : SproutColors
                                                                .forestGreen,
                                                    ),
                                                  ),
                                                if (hasMeals)
                                                  Container(
                                                    width: 4,
                                                    height: 4,
                                                    margin:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 1,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      color: isSelected
                                                          ? Colors.white
                                                          : (isToday
                                                                ? SproutColors
                                                                      .forestGreen
                                                                : SproutColors
                                                                      .sproutGreen),
                                                    ),
                                                  ),
                                                if (!isToday && !hasMeals)
                                                  const SizedBox(height: 4),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),

                        // Day Title & Quick Export Button
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  '${_dayNames[_selectedDay - 1]} Menu 🗓️',
                                  style: SproutTypography.h3().copyWith(
                                    fontFamilyFallback: const [
                                      'Segoe UI Emoji',
                                      'Noto Color Emoji',
                                      'Apple Color Emoji',
                                    ],
                                  ),
                                ),
                              ),
                              if (dayMeals.isNotEmpty)
                                SproutBouncyTap(
                                  onTap: () =>
                                      _exportToGrocery(wholeWeek: false),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SproutColors.accent.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: SproutRadii.borderPill,
                                      border: Border.all(
                                        color: SproutColors.accent.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        KitchenIcon(
                                          KitchenSymbol.basket,
                                          size: 17,
                                          color: SproutColors.accent,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Add to Groceries',
                                          style:
                                              SproutTypography.caption(
                                                color: SproutColors.accent,
                                              ).copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    sliver: SliverList.list(
                      children: [
                        for (final type in [
                          MealType.breakfast,
                          MealType.lunch,
                          MealType.snack,
                          MealType.dinner,
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _buildMealSlot(type, dayMeals),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editMealServings(MealPlanItem item) async {
    var servings = (item.servings ?? item.recipe.servings).clamp(1, 24);
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Planned servings'),
            content: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Fewer servings',
                  onPressed: servings > 1
                      ? () => setDialogState(() => servings--)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                Text(servings.toString()),
                IconButton(
                  tooltip: 'More servings',
                  onPressed: servings < 24
                      ? () => setDialogState(() => servings++)
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(servings),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
    if (selected == null || !mounted) return;
    await ref
        .read(mealPlanProvider.notifier)
        .addOrUpdateMeal(
          dayOfWeek: item.dayOfWeek,
          mealType: item.mealType,
          recipe: item.recipe,
          plannedDate: item.date,
          servings: selected,
          note: item.note,
        );
  }

  Widget _buildMealSlot(MealType type, List<MealPlanItem> dayMeals) {
    final meals = dayMeals.where((m) => m.mealType == type);
    final (tint, icon) = switch (type) {
      MealType.breakfast => (SproutTint.mango, Icons.wb_twilight_rounded),
      MealType.lunch => (SproutTint.mint, Icons.ramen_dining_rounded),
      MealType.snack => (SproutTint.peach, Icons.bakery_dining_rounded),
      MealType.dinner => (SproutTint.lilac, Icons.nights_stay_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: SproutColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: SproutColors.sage.withValues(alpha: .24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: tint.of(context),
                child: type == MealType.lunch
                    ? KitchenIcon(
                        KitchenSymbol.bowl,
                        color: SproutColors.primaryInk,
                        size: 24,
                      )
                    : Icon(icon, color: SproutColors.primaryInk, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(type.label, style: SproutTypography.bodyBold()),
              ),
              IconButton.filledTonal(
                tooltip: meals.isEmpty
                    ? 'Add ${type.label}'
                    : 'Add another recipe',
                onPressed: () => _pickAndAssignMeal(type),
                style: IconButton.styleFrom(
                  backgroundColor: tint.of(context),
                  foregroundColor: SproutColors.primaryInk,
                ),
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          if (meals.isNotEmpty) const SizedBox(height: 10),
          for (final meal in meals) ...[
            _buildPlannedRecipeCard(meal.recipe, servings: meal.servings),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.people_outline),
                  label: Text(
                    '${meal.servings ?? meal.recipe.servings} ${(meal.servings ?? meal.recipe.servings) == 1 ? 'serving' : 'servings'}',
                  ),
                  onPressed: () => _editMealServings(meal),
                ),
                TextButton(
                  onPressed: () =>
                      ref.read(mealPlanProvider.notifier).removeMeal(meal.id),
                  child: const Text('Remove'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlannedRecipeCard(Recipe recipe, {int? servings}) {
    return SproutBouncyTap(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RecipeDetailScreen(recipe: recipe)),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: SproutColors.canvas,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: SproutColors.sage.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            // Thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 68,
                height: 68,
                child: SproutRecipeImage(
                  imageUrl: recipe.imageUrl,
                  cuisine: recipe.cuisine,
                  height: 68,
                  width: 68,
                ),
              ),
            ),
            const SizedBox(width: 14),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recipe.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SproutTypography.bodyBold().copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      SproutDietBadge(diet: recipe.diet),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.timer_outlined,
                        size: 13,
                        color: SproutColors.secondaryInk,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${recipe.totalTimeMins}m',
                        style: SproutTypography.caption(
                          color: SproutColors.secondaryInk,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Cook Button
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: SproutColors.sproutGreen,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.soup_kitchen_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        CookingScreen(recipe: recipe, servings: servings),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

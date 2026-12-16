import '../../../models/meal_plan_item.dart';
import '../../../repositories/nutrition_service.dart';
import '../../../design/components/sprout_frost.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../design/colors.dart';

import '../../../design/radii.dart';
import '../../../design/typography.dart';
import '../../../models/cook_history_item.dart';

/// Displays daily cumulative calorie & macro progress against the user's
/// customizable daily goal based on meals cooked today.
class DailyMacroBudgetCard extends StatefulWidget {
  final List<CookHistoryItem> cookHistory;

  final List<MealPlanItem> planned;
  final DateTime? day;
  const DailyMacroBudgetCard({
    super.key,
    required this.cookHistory,
    this.planned = const [],
    this.day,
  });

  @override
  State<DailyMacroBudgetCard> createState() => _DailyMacroBudgetCardState();
}

class _DailyMacroBudgetCardState extends State<DailyMacroBudgetCard> {
  static const String _targetKcalKey = 'sprout_daily_calorie_target';
  int _dailyTargetKcal = 2000;

  @override
  void initState() {
    super.initState();
    _loadTarget();
  }

  Future<void> _loadTarget() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_targetKcalKey);
      if (saved != null && saved >= 1200 && saved <= 4500 && mounted) {
        setState(() => _dailyTargetKcal = saved);
      }
    } catch (_) {}
  }

  Future<void> _saveTarget(int kcal) async {
    setState(() => _dailyTargetKcal = kcal);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_targetKcalKey, kcal);
    } catch (_) {}
  }

  Future<void> _showEditTargetDialog() async {
    int draft = _dailyTargetKcal;
    final result = await showDialog<int>(
      context: context,
      barrierColor: Colors.black38,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          void adjust(int v) {
            HapticFeedback.selectionClick();
            update(() => draft = v);
          }

          return Dialog(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            elevation: 0,
            insetPadding: const EdgeInsets.all(22),
            child: SproutFrost(
              radius: 32,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: SproutColors.butter,
                          child: Icon(
                            Icons.local_fire_department_rounded,
                            color: SproutColors.forestGreen,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Daily Calorie Goal',
                            style: SproutTypography.h3(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        IconButton.filledTonal(
                          tooltip: 'Subtract 100 kcal',
                          onPressed: draft > 1200
                              ? () => adjust(draft - 100)
                              : null,
                          icon: const Icon(Icons.remove),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              AnimatedSwitcher(
                                duration: Duration(
                                  milliseconds:
                                      MediaQuery.disableAnimationsOf(ctx)
                                      ? 0
                                      : 160,
                                ),
                                child: Text(
                                  '$draft',
                                  key: ValueKey(draft),
                                  style: SproutTypography.h3().copyWith(
                                    fontSize: 34,
                                  ),
                                ),
                              ),
                              Text(
                                'kcal per day',
                                style: SproutTypography.caption(),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Add 100 kcal',
                          onPressed: draft < 4500
                              ? () => adjust(draft + 100)
                              : null,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Slider(
                      value: draft.toDouble(),
                      min: 1200,
                      max: 4500,
                      divisions: 33,
                      activeColor: SproutColors.accent,
                      onChanged: (v) => adjust(v.round()),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('1,200', style: SproutTypography.caption()),
                        Text('4,500', style: SproutTypography.caption()),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: SproutColors.forestGreen,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(ctx, draft),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('Save goal'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (mounted && result != null) await _saveTarget(result);
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark ||
        SproutColors.isDarkMode;
    final now = widget.day ?? DateTime.now();
    final cookedToday = widget.cookHistory.where((item) {
      return item.cookedAt.year == now.year &&
          item.cookedAt.month == now.month &&
          item.cookedAt.day == now.day;
    }).toList();

    final mealsWithNutrition = cookedToday
        .where(
          (item) =>
              item.nutritionPerServing != null && (item.portions ?? 0) > 0,
        )
        .toList();
    final estimatedNutrition = mealsWithNutrition
        .map(
          (item) => item.nutritionPerServing!.scale(item.portions!.toDouble()),
        )
        .toList();
    final loggedCalories = estimatedNutrition.fold(
      0,
      (sum, n) => sum + n.calories,
    );
    // Allocate each logged portion once, even when a recipe appears in several slots.
    final logged = <String, int>{};
    for (final entry in mealsWithNutrition) {
      logged.update(
        entry.recipeId,
        (n) => n + entry.portions!,
        ifAbsent: () => entry.portions!,
      );
    }
    var plannedPortions = 0;
    for (final meal in widget.planned.where(
      (m) => DateUtils.isSameDay(m.date, now),
    )) {
      final key = meal.recipe.id;
      final count = meal.servings ?? meal.recipe.servings;
      if (count <= 0) continue;
      final cooked = logged[key] ?? 0;
      final covered = cooked.clamp(0, count);
      logged[key] = cooked - covered;
      if (covered == count) continue;
      final remaining = count - covered;
      plannedPortions += remaining;
      estimatedNutrition.add(
        NutritionService.calculateHeuristicNutrition(meal.recipe)
            .scale(remaining.toDouble()),
      );
    }
    final estCalories = estimatedNutrition.fold(
      0,
      (sum, item) => sum + item.calories,
    );
    final estProtein = estimatedNutrition.fold(
      0,
      (sum, item) => sum + item.proteinG,
    );
    final estCarbs = estimatedNutrition.fold(
      0,
      (sum, item) => sum + item.carbsG,
    );
    final estFat = estimatedNutrition.fold(0, (sum, item) => sum + item.fatG);

    final progress =
        (_dailyTargetKcal > 0 ? estCalories / _dailyTargetKcal : 0.0).clamp(
          0.0,
          1.0,
        );
    final headingColor = isDark
        ? SproutColors.nightPrimaryInk
        : SproutColors.forestGreen;
    final accentColor = isDark
        ? SproutColors.nightAccent
        : SproutColors.forestGreen;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: SproutColors.surface,
        borderRadius: SproutRadii.card,
        border: Border.all(color: SproutColors.sage.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: SproutColors.primaryInk.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.pie_chart_rounded, size: 18, color: accentColor),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Daily Nutrition Budget',
                        style: TextStyle(
                          fontFamily: 'Fraunces',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: headingColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Goal: $_dailyTargetKcal kcal',
                onPressed: _showEditTargetDialog,
                icon: Icon(Icons.tune_rounded, color: accentColor, size: 20),
              ),
            ],
          ),
          Row(
            children: [
              SizedBox.square(
                dimension: 76,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: progress),
                        duration: Duration(
                          milliseconds: MediaQuery.disableAnimationsOf(context)
                              ? 0
                              : 450,
                        ),
                        builder: (_, v, _) => CircularProgressIndicator(
                          value: v,
                          strokeCap: StrokeCap.round,
                          strokeWidth: 7,
                          backgroundColor: SproutColors.sage.withValues(
                            alpha: .25,
                          ),
                          color: accentColor,
                        ),
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()}%',
                      style: SproutTypography.bodyBold(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$estCalories',
                      style: SproutTypography.h3().copyWith(fontSize: 28),
                    ),
                    Text(
                      'of $_dailyTargetKcal kcal',
                      style: SproutTypography.bodyBold(),
                    ),
                    Text(
                      plannedPortions > 0
                          ? '$loggedCalories logged · ${estCalories - loggedCalories} planned'
                          : '${cookedToday.length} ${cookedToday.length == 1 ? 'meal' : 'meals'} today',
                      style: SproutTypography.caption(),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const SizedBox(height: 8),
          Text(
            plannedPortions > 0
                ? 'Estimate includes $plannedPortions planned ${plannedPortions == 1 ? 'serving' : 'servings'} for today.'
                : cookedToday.length > mealsWithNutrition.length
                ? 'Estimated totals from logged portions. Some cooks have no nutrition logged.'
                : 'Estimated totals from logged portions.',
            style: SproutTypography.caption(color: SproutColors.secondaryInk),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _MacroPill(
                label: 'Protein',
                grams: estProtein,
                color: const Color(0xFF43A047),
              ),
              const SizedBox(width: 8),
              _MacroPill(
                label: 'Carbs',
                grams: estCarbs,
                color: const Color(0xFF1E88E5),
              ),
              const SizedBox(width: 8),
              _MacroPill(
                label: 'Fat',
                grams: estFat,
                color: const Color(0xFFE65100),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  final String label;
  final int grams;
  final Color color;

  const _MacroPill({
    required this.label,
    required this.grams,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${grams}g', style: SproutTypography.bodyBold()),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: SproutTypography.caption()),
            ),
          ],
        ),
      ),
    );
  }
}

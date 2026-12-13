import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/meal_plan_item.dart';
import '../../../providers/app_providers.dart';
import '../../../design/theme.dart';

import 'package:flutter/material.dart';

import '../../../design/components/sprout_bouncy_tap.dart';
import '../../../design/sprout_assets.dart';
import '../../../design/sprout_haptics.dart';
import '../../planner/meal_planner_screen.dart';

import '../../../design/components/sprout_illustration.dart';
import '../../../design/typography.dart';

class SproutWeeklyPlannerCard extends ConsumerWidget {
  final VoidCallback? onCustomTap;

  const SproutWeeklyPlannerCard({super.key, this.onCustomTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meals = ref.watch(mealPlanProvider).value ?? [];
    final today = DateTime.now();
    final monday = MealPlanItem.weekStart(today);
    void open(DateTime date) {
      SproutHaptics.selection();
      if (onCustomTap != null) {
        onCustomTap!();
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => MealPlannerScreen(initialDate: date)),
      );
    }

    final colors = context.sproutColors;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 312),
        padding: const EdgeInsets.fromLTRB(8, 3, 8, 10),
        decoration: BoxDecoration(
          color: SproutTint.lilac.of(context),
          borderRadius: BorderRadius.circular(26),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SproutBouncyTap(
              enableHaptic: false,
              onTap: () => open(today),
              child: Semantics(
                label: 'Plan your week',
                excludeSemantics: true,
                button: true,
                onTap: () => open(today),
                child: Row(
                  children: [
                    const SproutIllustration(SproutAssets.mascotIdle, size: 54),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Plan your week',
                        style: SproutTypography.bodyBold(),
                      ),
                    ),
                    const Icon(Icons.arrow_forward_rounded, size: 20),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
            Row(
              children: List.generate(7, (i) {
                final date = DateTime(
                  monday.year,
                  monday.month,
                  monday.day + i,
                );
                final active = DateUtils.isSameDay(date, today);
                final count = meals
                    .where((m) => DateUtils.isSameDay(m.date, date))
                    .length;
                final ink = active ? colors.surface : colors.textPrimary;
                return Expanded(
                  child: Semantics(
                    button: true,
                    label:
                        '${MaterialLocalizations.of(context).formatFullDate(date)}, $count planned meals',
                    child: SproutBouncyTap(
                      enableHaptic: false,
                      onTap: () => open(date),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        decoration: BoxDecoration(
                          color: active
                              ? colors.textPrimary
                              : colors.surface.withValues(alpha: .55),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'MTWTFSS'[i],
                              style: SproutTypography.caption(color: ink),
                            ),
                            Text(
                              '${date.day}',
                              style: SproutTypography.smallBold(color: ink),
                            ),
                            const SizedBox(height: 2),
                            Container(
                              height: 4,
                              width: 4,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: count > 0 ? ink : Colors.transparent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

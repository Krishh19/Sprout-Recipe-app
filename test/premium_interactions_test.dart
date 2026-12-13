import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sprout/design/components/living_sprout.dart';
import 'package:sprout/design/sprout_assets.dart';
import 'package:sprout/design/theme.dart';
import 'package:sprout/features/recipes/recipe_detail_screen.dart';
import 'package:sprout/features/home/widgets/sprout_weekly_planner_card.dart';
import 'package:sprout/models/recipe.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Widget root(Widget child) => ProviderScope(
    child: MaterialApp(
      theme: SproutTheme.lightTheme,
      home: Scaffold(body: child),
    ),
  );
  testWidgets(
    'Reduced motion keeps the waving mascot still across idle intervals',
    (tester) async {
      await tester.pumpWidget(
        root(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: LivingSprout(SproutAssets.mascotWave, size: 120),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(find.byType(Image), findsOneWidget);
    },
  );
  testWidgets('Week preview opens a selected day', (tester) async {
    final today = DateTime.now();
    final day = DateTime(
      today.year,
      today.month,
      today.day - today.weekday + 3,
    );
    await tester.pumpWidget(root(const SproutWeeklyPlannerCard()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('${day.day}'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Wednesday Menu'), findsOneWidget);
  });
  testWidgets(
    'Gathering one duplicate ingredient remains independent when scaling',
    (tester) async {
      const recipe = Recipe(
        id: 'checklist',
        title: 'Rice pot',
        description: '',
        ingredients: ['1 cup rice', '1 cup rice'],
        cleanedIngredients: ['rice'],
        instructions: ['Boil rice.'],
        totalTimeMins: 12,
        cuisine: 'Indian',
      );
      await tester.pumpWidget(root(const RecipeDetailScreen(recipe: recipe)));
      await tester.pumpAndSettle();
      final rice = find.text('1 cup rice');
      await tester.ensureVisible(rice.first);
      await tester.pumpAndSettle();
      await tester.tap(rice.first);
      await tester.pumpAndSettle();
      expect(find.text('1 of 2 gathered'), findsOneWidget);
      final more = find.byIcon(Icons.add_rounded).first;
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text('2 cup rice'), findsNWidgets(2));
      expect(find.text('1 of 2 gathered'), findsOneWidget);
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sprout/features/profile/widgets/daily_macro_budget_card.dart';
import 'package:sprout/features/shopping/grocery_preview.dart';
import 'package:sprout/features/main_shell_screen.dart';
import 'package:sprout/features/planner/meal_planner_screen.dart';
import 'package:sprout/models/meal_plan_item.dart';
import 'package:sprout/models/cook_history_item.dart';
import 'package:sprout/models/nutrition_info.dart';
import 'package:sprout/providers/app_providers.dart';
import 'package:sprout/repositories/nutrition_service.dart';
import 'package:sprout/repositories/recipe_repository.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
    'Only checked groceries are sent, including optional pantry items',
    (tester) async {
      List<String>? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () async {
                  result = await previewGroceries(
                    ctx,
                    all: ['Peas', 'Rice', 'Oil'],
                    missing: ['Peas', 'Rice'],
                  );
                },
                child: const Text('Review'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3 selected'), findsOneWidget);
      await tester.tap(find.text('Peas'));
      await tester.tap(find.text('Rice'));
      await tester.pump();
      expect(find.text('0 of 3 selected'), findsOneWidget);
      await tester.tap(find.text('Add to list'));
      await tester.pump();
      expect(result, isNull);
      await tester.tap(find.text('Oil'));
      await tester.pump();
      await tester.tap(find.text('Add to list'));
      await tester.pumpAndSettle();
      expect(result, ['Oil']);
    },
  );
  testWidgets('Daily budget reconciles portions and excludes tomorrow', (
    tester,
  ) async {
    final date = DateTime(2026, 12, 14);
    final recipe = RecipeRepository.fallbackRecipes.first;
    final calories = NutritionService.calculateHeuristicNutrition(recipe)
        .calories;
    MealPlanItem meal(int id, DateTime day, int servings) => MealPlanItem(
      id: '$id',
      dayOfWeek: day.weekday,
      mealType: MealType.lunch,
      recipe: recipe,
      plannedDate: day,
      createdAt: date,
      servings: servings,
    );
    final log = CookHistoryItem(
      id: 'cook',
      recipeId: recipe.id,
      recipeTitle: recipe.title,
      cuisine: recipe.cuisine,
      totalTimeMins: 23,
      cookedAt: date,
      portions: 2,
      nutritionPerServing: const NutritionInfo(
        calories: 200,
        proteinG: 10,
        carbsG: 20,
        fatG: 4,
        fiberG: 3,
      ),
    );
    Future<void> show(List<MealPlanItem> plan) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DailyMacroBudgetCard(
            day: date,
            cookHistory: [log],
            planned: plan,
          ),
        ),
      ),
    );
    await show([
      meal(1, date, 1),
      meal(2, date, 2),
      meal(3, DateTime(2026, 12, 15), 4),
    ]);
    expect(find.text('${400 + calories}'), findsOneWidget);
    expect(find.text('400 logged · $calories planned'), findsOneWidget);
    await show([meal(1, date, 2)]);
    expect(find.text('400'), findsOneWidget);
  });
  testWidgets('Picks, calendar and quick meals are ordered and can expand', (
    tester,
  ) async {
    final recipes = List.generate(
      6,
      (i) => RecipeRepository.fallbackRecipes.first.copyWith(
        id: 'r$i',
        totalTimeMins: 15,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          quickRecipesProvider.overrideWith((ref) async => recipes),
          trendingRecipesProvider.overrideWith((ref) async => recipes),
        ],
        child: const MaterialApp(home: MainShellScreen(initialIndex: 0)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Today’s picks'), lessThan(top('Plan your week')));
    expect(top('Plan your week'), lessThan(top('Quick meals')));
    await tester.ensureVisible(find.text('More quick meals'));
    await tester.pump();
    await tester.tap(find.text('More quick meals'));
    await tester.pump();
    expect(find.text('Show fewer'), findsOneWidget);
  });
  testWidgets(
    'Week controls scroll away and the planner toolbar stays visible',
    (tester) async {
      tester.view.physicalSize = const Size(360, 540);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: MealPlannerScreen())),
      );
      await tester.pump();
      final top = tester.getTopLeft(find.text('Today')).dy;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Today')).dy, lessThan(top - 100));
      expect(find.text('Meal Planner').hitTestable(), findsOneWidget);
    },
  );
}

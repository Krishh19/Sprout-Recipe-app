import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sprout/features/cooking/widgets/multi_timer_drawer.dart';
import 'package:sprout/features/profile/widgets/daily_macro_budget_card.dart';
import 'package:sprout/features/startup/sprout_splash_screen.dart';
import 'package:sprout/models/cook_history_item.dart';
import 'package:sprout/models/cook_session.dart';
import 'package:sprout/models/cooking_timer.dart';
import 'package:sprout/models/nutrition_info.dart';
import 'package:sprout/repositories/recipe_repository.dart';
import 'package:sprout/repositories/pantry_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_local_notifications'), (m) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_local_notifications'), null);
  });

  group('Startup Screen Tests', () {
    testWidgets('startup shows the brand and offers retry after a boot error', (tester) async {
      bool retried = false;
      await tester.pumpWidget(
        MaterialApp(home: SproutSplashScreen(onRetry: () => retried = true)),
      );
      await tester.pumpAndSettle();
      expect(find.text('sprout'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(retried, isTrue);
    });
  });

  group('Section 6.1 ShelfLifeHelper & Pantry Auto-Expiry Tests', () {
    test('ShelfLifeHelper assigns realistic days by perishability', () {
      expect(ShelfLifeHelper.estimateShelfLifeDays('chicken breast'), 2);
      expect(ShelfLifeHelper.estimateShelfLifeDays('fresh spinach'), 3);
      expect(ShelfLifeHelper.estimateShelfLifeDays('paneer'), 5);
      expect(ShelfLifeHelper.estimateShelfLifeDays('tomato'), 7);
      expect(ShelfLifeHelper.estimateShelfLifeDays('onion'), 21);
      expect(ShelfLifeHelper.estimateShelfLifeDays('basmati rice'), 180);
    });

    test('Concurrent additions keep custom dates and quantities from earlier scans', () async {
      final repo = PantryRepository();
      await repo.addItems(['spinach']);
      final before = (await repo.fetchPantryItems()).single;
      final expiry = DateTime(2030, 1, 8);
      await repo.updateItemDetails(before.id, quantity: '2 bunches', expiresAt: expiry);

      await Future.wait([
        repo.addItems([' Spinach ', 'tomato']),
        repo.addItems(['garlic']),
      ]);

      final items = await repo.fetchPantryItems();
      final spinach = items.singleWhere((item) => item.id == before.id);
      expect(items.map((item) => item.name), unorderedEquals(['spinach', 'tomato', 'garlic']));
      expect(spinach.addedAt, before.addedAt);
      expect(spinach.expiresAt, expiry);
      expect(spinach.expiryEstimated, isFalse);
      expect(spinach.quantity, '2 bunches');
    });

    test('PantryRepository.addItems populates expiresAt dates automatically', () async {
      final repo = PantryRepository();
      await repo.addItems(['spinach', 'potato']);
      final items = await repo.fetchPantryItems();

      expect(items.length, 2);
      final spinach = items.firstWhere((e) => e.name == 'spinach');
      final potato = items.firstWhere((e) => e.name == 'potato');
      expect(spinach.expiresAt, isNotNull);
      expect(potato.expiresAt, isNotNull);
      expect(spinach.daysRemaining, lessThanOrEqualTo(3));
      expect(potato.daysRemaining, greaterThanOrEqualTo(20));
    });
  });

  group('Section 6.2 MultiTimerController Concurrent Countdown Tests', () {
    test('Runs multiple named timers concurrently and marks completion', () {
      var now = DateTime.utc(2026, 1, 1);
      final controller = MultiTimerController(
        recipeTitle: 'Pasta Night',
        now: () => now,
      );
      addTearDown(controller.dispose);

      controller.addTimer(label: 'Pasta Boiling', durationSeconds: 20);
      controller.addTimer(label: 'Sauce Simmer', durationSeconds: 10);

      expect(controller.value.length, 2);
      expect(controller.value[0].remainingSeconds, 20);
      expect(controller.value[1].remainingSeconds, 10);

      // Only one tick runs after the app has been suspended for 10 seconds.
      controller.toggleTimer(controller.value[0].id);
      now = now.add(const Duration(seconds: 10));
      controller.tickOnce();

      // First stayed paused at 20; second completed at 0
      expect(controller.value[0].remainingSeconds, 20);
      expect(controller.value[0].isCompleted, isFalse);
      expect(controller.value[1].remainingSeconds, 0);
      expect(controller.value[1].isCompleted, isTrue);
    });
  });

  test('Cooking session restores servings, source step, and timer deadline', () {
    final now = DateTime.utc(2026, 12, 10, 12);
    final session = CookSession(
      recipe: RecipeRepository.fallbackRecipes.first,
      currentStep: 2,
      servings: 3,
      stepTimer: CookingTimer(
        notificationId: 123,
        label: 'Step 1',
        totalSeconds: 60,
        pausedSeconds: 60,
        deadline: now.add(const Duration(minutes: 1)),
      ),
    );
    final restored = CookSession.fromJson(session.toJson());
    expect(restored.currentStep, 2);
    expect(restored.servings, 3);
    expect(restored.stepTimer?.label, 'Step 1');
    expect(restored.stepTimer?.remainingAt(now.add(const Duration(seconds: 25))), 35);
  });

  group('Section 6.4 DailyMacroBudgetCard Tests', () {
    testWidgets('Calculates daily calories and meals logged today', (tester) async {
      final today = DateTime.now();
      final yesterday = today.subtract(const Duration(days: 1));
      final history = [
        CookHistoryItem(
          id: 'c1',
          recipeId: 'r1',
          recipeTitle: 'Paneer Tikka',
          cuisine: 'Indian',
          totalTimeMins: 40,
          cookedAt: today,
          portions: 2,
          nutritionPerServing: const NutritionInfo(
            calories: 230, proteinG: 12, carbsG: 20, fatG: 10, fiberG: 3,
          ),
        ),
        CookHistoryItem(
          id: 'c2',
          recipeId: 'r2',
          recipeTitle: 'Yesterday Soup',
          cuisine: 'Continental',
          totalTimeMins: 20,
          cookedAt: yesterday,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DailyMacroBudgetCard(cookHistory: history),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Daily Nutrition Budget'), findsOneWidget);
      expect(find.text('460'), findsOneWidget);
      expect(find.textContaining('1 meal today'), findsOneWidget);
    });
  });
}

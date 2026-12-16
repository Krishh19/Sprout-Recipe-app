import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sprout/design/theme.dart';
import 'package:sprout/models/recipe.dart';
import 'package:sprout/repositories/saved_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Sprout regression checks', () {
    test('SavedRepository tracks deletion tombstones offline', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = SavedRepository();
      const recipe = Recipe(
        id: 'tombstone-recipe-1',
        title: 'Masala Chai',
        description: 'Spiced tea',
        ingredients: ['Tea', 'Milk'],
        cleanedIngredients: ['tea', 'milk'],
        instructions: ['Boil together'],
        totalTimeMins: 10,
        servings: 2,
        cuisine: 'Indian',
      );

      final savedNow = await repo.toggleFavorite(recipe);
      expect(savedNow, isTrue);
      expect((await repo.fetchSavedRecipes()).length, 1);

      final removedNow = await repo.toggleFavorite(recipe);
      expect(removedNow, isFalse);
      expect((await repo.fetchSavedRecipes()), isEmpty);

      final prefs = await SharedPreferences.getInstance();
      final tombstones = prefs.getStringList('sprout_deleted_saved_ids') ?? [];
      expect(tombstones, contains('tombstone-recipe-1'));
    });

    testWidgets('SproutColorScheme ThemeExtension exposes light and dark tokens', (tester) async {
      late SproutColorScheme capturedLight;
      late SproutColorScheme capturedDark;

      await tester.pumpWidget(
        MaterialApp(
          theme: SproutTheme.lightTheme,
          home: Builder(builder: (context) {
            capturedLight = context.sproutColors;
            return const SizedBox();
          }),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('dark_theme_app'),
          theme: SproutTheme.darkTheme,
          home: Builder(builder: (context) {
            capturedDark = context.sproutColors;
            return const SizedBox();
          }),
        ),
      );

      expect(capturedLight.warmPaper, isNot(equals(capturedDark.warmPaper)));
      expect(capturedLight.surface, isNot(equals(capturedDark.surface)));
    });
  });
}

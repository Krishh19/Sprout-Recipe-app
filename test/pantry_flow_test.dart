import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sprout/core/ingredient_matcher.dart';
import 'package:sprout/design/theme.dart';
import 'package:sprout/features/home/widgets/ingredient_picker.dart';
import 'package:sprout/features/shopping/shopping_list_screen.dart';
import 'package:sprout/models/shopping_item.dart';
import 'package:sprout/providers/app_providers.dart';
import 'package:sprout/repositories/pantry_repository.dart';
import 'package:sprout/repositories/recipe_repository.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'Pantry suggestions match whole ingredients, including common plurals',
    () async {
      expect(
        IngredientMatcher.isMatch(
          userItem: 'tomato',
          recipeIngredient: '2 tomatoes',
        ),
        isTrue,
      );
      expect(
        IngredientMatcher.isMatch(
          userItem: 'potatoes',
          recipeIngredient: 'potato',
        ),
        isTrue,
      );
      expect(
        IngredientMatcher.isMatch(
          userItem: 'egg',
          recipeIngredient: 'eggplant',
        ),
        isFalse,
      );
      final repo = RecipeRepository();
      expect(
        await repo.matchRecipes(userIngredients: ['tomato'], maxTime: 1),
        isEmpty,
      );
      expect(
        await repo.matchRecipes(
          userIngredients: ['potato'],
          cuisineFilter: 'Italian',
        ),
        isEmpty,
      );
      expect(
        await repo.matchRecipes(userIngredients: ['tomato'], limit: 0),
        isEmpty,
      );
      expect(
        await repo.matchRecipes(
          userIngredients: ['dragon fruit'],
          staples: ['salt', 'onion'],
        ),
        isEmpty,
      );
      final hits = await repo.matchRecipes(
        userIngredients: ['paneer', 'PANEER'],
        staples: ['salt', 'onion'],
        limit: 1,
      );
      expect(
        hits.single.matchedIngredients,
        containsAll(['paneer', 'salt', 'onion']),
      );
      expect(hits.single.missingIngredients, isNot(contains('salt')));
    },
  );

  test(
    'An intentionally empty staples list stays empty across restarts',
    () async {
      await PantryRepository().saveStaples([]);
      expect(await PantryRepository().fetchStaples(), isEmpty);
    },
  );

  testWidgets(
    'Ingredient tiles and typed lists share persistent pantry state',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      tester.view.physicalSize = const Size(320, 650);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: SproutTheme.lightTheme,
            home: const Scaffold(
              body: SingleChildScrollView(child: IngredientPicker()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paneer'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'rice, Tomato, paneer');
      await tester.tap(find.byTooltip('Add to pantry'));
      await tester.pumpAndSettle();
      expect(find.byType(InputChip), findsNWidgets(3));
      expect(await PantryRepository().fetchPantry(), [
        'paneer',
        'rice',
        'tomato',
      ]);
      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.pumpAndSettle();
      expect(container.read(pantryProvider).requireValue, ['paneer', 'rice']);
    },
  );

  testWidgets(
    'Purchased grocery transfer preserves checked items and existing pantry data',
    (tester) async {
      final item = ShoppingItem(
        id: 'fixture',
        name: 'Tomato',
        isBought: true,
        createdAt: DateTime.now(),
      );
      SharedPreferences.setMockInitialValues({
        'sprout_offline_shopping_list': [
          jsonEncode(item.toJson()),
          jsonEncode(
            item.copyWith(id: 'other', name: 'Milk', isBought: false).toJson(),
          ),
        ],
        'sprout_pantry_items': ['rice'],
      });
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: SproutTheme.lightTheme,
            home: const ShoppingListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add 1 to pantry'));
      await tester.pumpAndSettle();
      expect(await PantryRepository().fetchPantry(), ['rice', 'tomato']);
      expect(find.text('Add 1 to pantry'), findsNothing);
      expect(find.text('Purchased (1)'), findsOneWidget);
    },
  );
}

import 'dart:async';

import '../design/sprout_ingredient_formatter.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/receipt_parser.dart';
import '../core/dietary_restrictions.dart';

import '../models/collection.dart';
import '../models/cook_history_item.dart';
import '../models/cook_session.dart';
import '../services/notification_service.dart';
import '../models/meal_plan_item.dart';
import '../models/pantry_item.dart';
import '../models/recipe.dart';
import '../models/shopping_item.dart';
import '../repositories/cook_session_repository.dart';
import '../repositories/meal_plan_repository.dart';
import '../repositories/pantry_repository.dart';
import '../repositories/recipe_repository.dart';
import '../repositories/saved_repository.dart';
import '../repositories/scanner_repository.dart';
import '../repositories/shopping_repository.dart';
import '../core/config.dart';
import '../core/ingredient_matcher.dart';
import '../models/nutrition_info.dart';
import '../repositories/nutrition_service.dart';
import '../repositories/substitution_service.dart';
export 'theme_provider.dart';

// Repositories
final recipeRepositoryProvider = Provider((ref) => RecipeRepository());
final savedRepositoryProvider = Provider((ref) => SavedRepository());
final scannerRepositoryProvider = Provider((ref) => ScannerRepository());
final shoppingRepositoryProvider = Provider((ref) => ShoppingRepository());
final substitutionServiceProvider = Provider<SubstitutionService>((ref) {
  if (AppConfig.useGenkitSubstitutions) {
    return GenkitSubstitutionService();
  }
  return GeminiSubstitutionService();
});
final pantryRepositoryProvider = Provider((ref) => PantryRepository());
final cookSessionRepositoryProvider = Provider(
  (ref) => CookSessionRepository(),
);
final mealPlanRepositoryProvider = Provider((ref) => MealPlanRepository());
final nutritionServiceProvider = Provider((ref) => NutritionService());

final recipeNutritionProvider = FutureProvider.family<NutritionInfo, Recipe>((
  ref,
  recipe,
) async {
  final service = ref.watch(nutritionServiceProvider);
  return service.getNutrition(recipe);
});

String? preferredDietCode(List<String> preferences) {
  if (preferences.contains('Vegan')) return 'vegan';
  if (preferences.contains('Vegetarian')) return 'veg';
  if (preferences.contains('Eggitarian')) return 'egg';
  if (preferences.contains('Non-veg')) return 'non-veg';
  return null;
}

// Home Carousels
// Refresh daily recommendations and today's budget at local midnight.
final kitchenDayProvider = Provider.autoDispose<DateTime>((ref) {
  final now = DateTime.now();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(tomorrow.difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return DateTime(now.year, now.month, now.day);
});

final trendingRecipesProvider = FutureProvider<List<Recipe>>((ref) async {
  final repo = ref.watch(recipeRepositoryProvider);
  final prefs = ref.watch(preferencesProvider);
  final diet = preferredDietCode(prefs);
  final restrictions = DietaryRestriction.fromPreferences(prefs);
  final recipes = await repo.fetchTrendingRecipes(limit: 12, diet: diet);
  return recipes
      .where((recipe) => !DietaryRestrictions.hasConflict(recipe, restrictions))
      .toList();
});

final quickRecipesProvider = FutureProvider<List<Recipe>>((ref) async {
  final repo = ref.watch(recipeRepositoryProvider);
  final prefs = ref.watch(preferencesProvider);
  final diet = preferredDietCode(prefs);
  final restrictions = DietaryRestriction.fromPreferences(prefs);
  final recipes = await repo.fetchQuickRecipes(
    maxMinutes: 30,
    limit: 12,
    diet: diet,
  );
  return recipes
      .where((recipe) => !DietaryRestrictions.hasConflict(recipe, restrictions))
      .toList();
});

// Saved Recipes State
class SavedRecipesNotifier extends AsyncNotifier<List<Recipe>> {
  @override
  Future<List<Recipe>> build() async {
    final repo = ref.watch(savedRepositoryProvider);
    return repo.fetchSavedRecipes();
  }

  Future<void> toggleFavorite(Recipe recipe) async {
    final repo = ref.read(savedRepositoryProvider);
    final isSaved = await repo.toggleFavorite(recipe);

    state = AsyncData(
      state.value?.map((r) {
            if (r.id == recipe.id) {
              return r.copyWith(isSaved: isSaved);
            }
            return r;
          }).toList() ??
          [],
    );

    // Refresh full list
    final updated = await repo.fetchSavedRecipes();
    state = AsyncData(updated);
  }
}

final savedRecipesProvider =
    AsyncNotifierProvider<SavedRecipesNotifier, List<Recipe>>(
      SavedRecipesNotifier.new,
    );

// Collections State
class CollectionsNotifier extends AsyncNotifier<List<RecipeCollection>> {
  @override
  Future<List<RecipeCollection>> build() async {
    final repo = ref.watch(savedRepositoryProvider);
    return repo.fetchCollections();
  }

  Future<void> addCollection(String name, String description) async {
    final repo = ref.read(savedRepositoryProvider);
    final created = await repo.createCollection(name, description);
    final current = state.value ?? [];
    state = AsyncData([...current, created]);
  }
}

final collectionsProvider =
    AsyncNotifierProvider<CollectionsNotifier, List<RecipeCollection>>(
      CollectionsNotifier.new,
    );

// Dietary Preferences
class PreferencesNotifier extends Notifier<List<String>> {
  static const String _key = 'sprout_user_preferences';

  @override
  List<String> build() {
    _load();
    return const [];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getStringList(_key) ?? const [];
  }

  Future<List<String>> readSaved() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_key) ?? const [];
  }

  Future<void> replace(Iterable<String> preferences) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = preferences.toSet().toList();
    if (!await prefs.setStringList(_key, updated)) {
      throw StateError('Could not save preferences');
    }
    if (ref.mounted) state = updated;
  }

  Future<void> toggle(String pref) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = List<String>.from(state);
    if (updated.contains(pref)) {
      updated.remove(pref);
    } else {
      updated.add(pref);
    }
    state = updated;
    await prefs.setStringList(_key, updated);
  }
}

final preferencesProvider = NotifierProvider<PreferencesNotifier, List<String>>(
  PreferencesNotifier.new,
);

// Pantry Staples State (Kitchen Essentials)
class PantryStaplesState {
  final List<String> staples;
  final bool isEnabled;

  const PantryStaplesState({this.staples = const [], this.isEnabled = true});

  PantryStaplesState copyWith({List<String>? staples, bool? isEnabled}) {
    return PantryStaplesState(
      staples: staples ?? this.staples,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }
}

class PantryStaplesNotifier extends AsyncNotifier<PantryStaplesState> {
  @override
  Future<PantryStaplesState> build() async {
    final repo = ref.watch(pantryRepositoryProvider);
    final staples = await repo.fetchStaples();
    final enabled = await repo.fetchStaplesEnabled();
    return PantryStaplesState(staples: staples, isEnabled: enabled);
  }

  Future<void> toggleEnabled() async {
    final repo = ref.read(pantryRepositoryProvider);
    final current = state.value ?? const PantryStaplesState();
    final next = !current.isEnabled;
    await repo.setStaplesEnabled(next);
    state = AsyncData(current.copyWith(isEnabled: next));
  }

  Future<void> toggleStaple(String staple) async {
    final repo = ref.read(pantryRepositoryProvider);
    final updated = await repo.toggleStaple(staple);
    final current = state.value ?? const PantryStaplesState();
    state = AsyncData(current.copyWith(staples: updated));
  }

  Future<void> addStaple(String staple) async {
    final repo = ref.read(pantryRepositoryProvider);
    final updated = await repo.addStaple(staple);
    final current = state.value ?? const PantryStaplesState();
    state = AsyncData(current.copyWith(staples: updated));
  }

  Future<void> resetToDefaults() async {
    final repo = ref.read(pantryRepositoryProvider);
    final updated = await repo.resetStaples();
    final current = state.value ?? const PantryStaplesState();
    state = AsyncData(current.copyWith(staples: updated));
  }
}

final pantryStaplesProvider =
    AsyncNotifierProvider<PantryStaplesNotifier, PantryStaplesState>(
      PantryStaplesNotifier.new,
    );

// Ingredient Scanner & Match state
class ScannerState {
  final List<String> detectedIngredients;
  final bool isScanning;
  final List<Recipe> matchedRecipes;
  final bool isMatching;
  final bool only100PercentMatch;

  const ScannerState({
    this.detectedIngredients = const [],
    this.isScanning = false,
    this.matchedRecipes = const [],
    this.isMatching = false,
    this.only100PercentMatch = false,
  });

  ScannerState copyWith({
    List<String>? detectedIngredients,
    bool? isScanning,
    List<Recipe>? matchedRecipes,
    bool? isMatching,
    bool? only100PercentMatch,
  }) {
    return ScannerState(
      detectedIngredients: detectedIngredients ?? this.detectedIngredients,
      isScanning: isScanning ?? this.isScanning,
      matchedRecipes: matchedRecipes ?? this.matchedRecipes,
      isMatching: isMatching ?? this.isMatching,
      only100PercentMatch: only100PercentMatch ?? this.only100PercentMatch,
    );
  }
}

class ScannerNotifier extends Notifier<ScannerState> {
  int _matchRequest = 0;

  @override
  ScannerState build() {
    ref.listen(preferencesProvider, (_, _) => unawaited(findMatches()));
    ref.listen(pantryStaplesProvider, (_, next) {
      if (!next.isLoading) unawaited(findMatches());
    });
    ref.listen(pantryProvider, (_, next) {
      final items = next.value;
      if (items == null) return;
      state = state.copyWith(detectedIngredients: items);
      unawaited(findMatches());
    });
    final items = ref.read(pantryProvider).value ?? const <String>[];
    if (items.isNotEmpty) Future.microtask(findMatches);
    return ScannerState(detectedIngredients: items);
  }

  Future<void> addIngredients(List<String> names) =>
      ref.read(pantryProvider.notifier).addItems(names);

  Future<void> addIngredient(String name) => addIngredients([name]);

  Future<void> removeIngredient(String name) =>
      ref.read(pantryProvider.notifier).removeItem(name);

  Future<void> clearIngredients() => ref.read(pantryProvider.notifier).clear();

  void toggle100PercentMatch() {
    state = state.copyWith(only100PercentMatch: !state.only100PercentMatch);
    findMatches();
  }

  Future<void> findMatches({int? maxTime, String? cuisine}) async {
    final request = ++_matchRequest;
    if (state.detectedIngredients.isEmpty) {
      state = state.copyWith(matchedRecipes: const [], isMatching: false);
      return;
    }
    state = state.copyWith(isMatching: true);
    final repo = ref.read(recipeRepositoryProvider);

    final staples = ref.read(pantryStaplesProvider).value;
    if (staples == null && ref.read(pantryStaplesProvider).isLoading) return;
    var results = await repo.matchRecipes(
      userIngredients: state.detectedIngredients,
      staples: staples != null && staples.isEnabled
          ? staples.staples
          : const [],
      maxTime: maxTime,
      cuisineFilter: cuisine,
    );

    if (!ref.mounted || request != _matchRequest) return;
    final prefs = ref.read(preferencesProvider);
    final diet = preferredDietCode(prefs);
    final restrictions = DietaryRestriction.fromPreferences(prefs);
    results = results
        .where(
          (recipe) =>
              (diet == null || recipe.diet == diet) &&
              !DietaryRestrictions.hasConflict(recipe, restrictions),
        )
        .toList();
    if (state.only100PercentMatch) {
      results = results.where((r) => r.missingIngredients.isEmpty).toList();
    }

    state = state.copyWith(matchedRecipes: results, isMatching: false);
  }
}

final scannerProvider = NotifierProvider<ScannerNotifier, ScannerState>(
  ScannerNotifier.new,
);

// Cook History State
class CookHistoryNotifier extends AsyncNotifier<List<CookHistoryItem>> {
  @override
  Future<List<CookHistoryItem>> build() async {
    final repo = ref.watch(savedRepositoryProvider);
    return repo.fetchCookHistory();
  }

  Future<void> recordCook(
    Recipe recipe, {
    int rating = 0,
    String difficulty = '',
    int? portions,
  }) async {
    final repo = ref.read(savedRepositoryProvider);
    final nutritionService = ref.read(nutritionServiceProvider);
    final nutrition = portions == null || portions == 0
        ? null
        : await nutritionService.cachedNutrition(recipe) ??
              NutritionService.calculateHeuristicNutrition(recipe);
    final item = await repo.recordCookHistory(
      recipe,
      rating: rating,
      difficulty: difficulty,
      nutritionPerServing: nutrition,
      portions: portions,
    );
    if (!ref.mounted) return;
    final current = state.value ?? [];
    state = AsyncData([item, ...current]);
  }
}

final cookHistoryProvider =
    AsyncNotifierProvider<CookHistoryNotifier, List<CookHistoryItem>>(
      CookHistoryNotifier.new,
    );

// Interactive Shopping List State
class ShoppingListNotifier extends AsyncNotifier<List<ShoppingItem>> {
  @override
  Future<List<ShoppingItem>> build() async {
    final repo = ref.watch(shoppingRepositoryProvider);
    return repo.fetchItems();
  }

  Future<void> addItems(List<String> names, {String? recipeTitle}) async {
    final repo = ref.read(shoppingRepositoryProvider);
    final updated = await repo.addItems(names, recipeTitle: recipeTitle);
    state = AsyncData(updated);
  }

  Future<void> addItem(String name, {String? recipeTitle}) async {
    await addItems([name], recipeTitle: recipeTitle);
  }

  Future<void> toggleBought(String id) async {
    final repo = ref.read(shoppingRepositoryProvider);
    final updated = await repo.toggleBought(id);
    state = AsyncData(updated);
  }

  Future<void> removeItem(String id) async {
    final repo = ref.read(shoppingRepositoryProvider);
    final updated = await repo.removeItem(id);
    state = AsyncData(updated);
  }

  Future<void> clearBought() async {
    final repo = ref.read(shoppingRepositoryProvider);
    final updated = await repo.clearBought();
    state = AsyncData(updated);
  }
}

final shoppingListProvider =
    AsyncNotifierProvider<ShoppingListNotifier, List<ShoppingItem>>(
      ShoppingListNotifier.new,
    );

// ─────────────────────────────────────────────────────────────
// Pantry — persisted ingredients powering "You Can Make Now"
// ─────────────────────────────────────────────────────────────
class PantryNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final repo = ref.watch(pantryRepositoryProvider);
    return repo.fetchPantry();
  }

  Future<void> addItems(List<String> names) async {
    final repo = ref.read(pantryRepositoryProvider);
    state = AsyncData(await repo.addItems(names));
  }

  Future<void> addPurchases(List<ReceiptItem> purchases) async {
    final repo = ref.read(pantryRepositoryProvider);
    state = AsyncData(await repo.addPurchases(purchases));
    ref.invalidate(pantryItemsProvider);
  }

  Future<void> removeItem(String name) async {
    final repo = ref.read(pantryRepositoryProvider);
    state = AsyncData(await repo.removeItem(name));
  }

  Future<void> clear() async {
    final repo = ref.read(pantryRepositoryProvider);
    state = AsyncData(await repo.clear());
  }
}

final pantryProvider = AsyncNotifierProvider<PantryNotifier, List<String>>(
  PantryNotifier.new,
);

/// Pantry inventory including the staples explicitly enabled in settings.
final availableIngredientsProvider = Provider<List<String>>((ref) {
  final pantry = ref.watch(pantryProvider).value ?? const <String>[];
  final staples = ref.watch(pantryStaplesProvider).value;
  return {
    ...pantry,
    if (staples != null && staples.isEnabled) ...staples.staples,
  }.toList();
});

class CookSessionNotifier extends AsyncNotifier<CookSession?> {
  @override
  Future<CookSession?> build() async {
    final repo = ref.watch(cookSessionRepositoryProvider);
    return repo.fetchSession();
  }

  Future<void> saveProgress(CookSession session) async {
    final repo = ref.read(cookSessionRepositoryProvider);
    final previous = state.value;
    if (previous != null && previous.recipe.id != session.recipe.id) {
      _cancelTimers(previous);
    }
    state = AsyncData(session);
    await repo.saveSession(session);
  }

  Future<void> clear() async {
    final repo = ref.read(cookSessionRepositoryProvider);
    final session = state.value;
    if (session != null) _cancelTimers(session);
    state = const AsyncData(null);
    await repo.clearSession();
  }

  void _cancelTimers(CookSession session) {
    for (final timer in [session.stepTimer, ...session.timers].nonNulls) {
      SproutNotificationService().syncTimer(
        timer.stopped(),
        recipeTitle: session.recipe.title,
      );
    }
  }
}

final cookSessionProvider =
    AsyncNotifierProvider<CookSessionNotifier, CookSession?>(
      CookSessionNotifier.new,
    );

// ─────────────────────────────────────────────────────────────
// Weekly Meal Planner State & Grocery Aggregator
// ─────────────────────────────────────────────────────────────
class MealPlanNotifier extends AsyncNotifier<List<MealPlanItem>> {
  @override
  Future<List<MealPlanItem>> build() async {
    final repo = ref.watch(mealPlanRepositoryProvider);
    return repo.fetchMealPlan();
  }

  Future<void> addOrUpdateMeal({
    required int dayOfWeek,
    required MealType mealType,
    required Recipe recipe,
    String? note,
    DateTime? plannedDate,
    int? servings,
  }) async {
    final repo = ref.read(mealPlanRepositoryProvider);
    final item = MealPlanItem(
      id: '${dayOfWeek}_${mealType.name}_${DateTime.now().microsecondsSinceEpoch}',
      dayOfWeek: dayOfWeek,
      mealType: mealType,
      recipe: recipe,
      note: note,
      plannedDate: plannedDate,
      servings: servings,
      createdAt: DateTime.now(),
    );
    final updated = await repo.addOrUpdateItem(item);
    state = AsyncData(updated);
  }

  Future<void> removeMeal(String id) async {
    final repo = ref.read(mealPlanRepositoryProvider);
    final updated = await repo.removeItem(id);
    state = AsyncData(updated);
  }

  Future<void> clearWeek({DateTime? week}) async {
    final repo = ref.read(mealPlanRepositoryProvider);
    final updated = await repo.clearWeek(week: week);
    state = AsyncData(updated);
  }

  /// Exports missing ingredients for scheduled meals into the Interactive Shopping List.
  /// If [forDay] is provided, exports only for that day (1-7), otherwise for the whole week.
  Future<List<String>> groceryIngredients({
    int? forDay,
    DateTime? week,
    bool includeOwned = false,
  }) async {
    final monday = week == null ? null : MealPlanItem.weekStart(week);
    final items = await future;
    final targetItems = items.where(
      (item) =>
          (forDay == null || item.dayOfWeek == forDay) &&
          (monday == null || MealPlanItem.weekStart(item.date) == monday),
    );

    final pantry = await ref.read(pantryRepositoryProvider).fetchPantry();
    final pantryRepo = ref.read(pantryRepositoryProvider);
    final staples = await pantryRepo.fetchStaplesEnabled()
        ? await pantryRepo.fetchStaples()
        : const <String>[];
    final owned = {...pantry, ...staples}.map((e) => e.toLowerCase()).toSet();

    final quantities = <(String, String?), double>{};
    final unmeasured = <String>{};
    for (final meal in targetItems) {
      final recipe = meal.recipe;
      final scale =
          (meal.servings ?? recipe.servings) /
          (recipe.servings > 0 ? recipe.servings : 1);
      final ingredients = recipe.ingredients.isNotEmpty
          ? recipe.ingredients
          : recipe.cleanedIngredients;
      for (final raw in ingredients) {
        if (raw.trim().isEmpty || raw.trim().toLowerCase() == 'ingredients') {
          continue;
        }
        final parsed = SproutIngredientFormatter.parseIngredient(raw);
        final name = parsed.primaryName.trim().toLowerCase();
        if (name.isEmpty ||
            (!includeOwned &&
                owned.any(
                  (item) => IngredientMatcher.isMatch(
                    userItem: item,
                    recipeIngredient: name,
                  ),
                ))) {
          continue;
        }
        final amount = parsed.numericAmount;
        if (amount == null) {
          unmeasured.add(name);
        } else {
          final key = (name, parsed.unit);
          quantities.update(
            key,
            (previous) => previous + amount * scale,
            ifAbsent: () => amount * scale,
          );
        }
      }
    }

    final measuredNames = quantities.keys.map((key) => key.$1).toSet();
    return [
      ...unmeasured.difference(measuredNames),
      for (final entry in quantities.entries)
        '${SproutIngredientFormatter.formatCombinedQuantity(entry.value, entry.key.$2)} ${entry.key.$1}',
    ]..sort();
  }

  Future<int> exportToShoppingList({int? forDay}) async {
    final ingredients = await groceryIngredients(forDay: forDay);
    if (ingredients.isNotEmpty) {
      await ref
          .read(shoppingListProvider.notifier)
          .addItems(ingredients, recipeTitle: 'Meal plan');
    }
    return ingredients.length;
  }
}

final mealPlanProvider =
    AsyncNotifierProvider<MealPlanNotifier, List<MealPlanItem>>(
      MealPlanNotifier.new,
    );

/// Structured pantry items with smart shelf-life expiry estimates
final pantryItemsProvider = FutureProvider<List<PantryItem>>((ref) async {
  // Re-evaluate whenever scanner detectedIngredients changes
  ref.watch(scannerProvider.select((s) => s.detectedIngredients));
  final repo = ref.watch(pantryRepositoryProvider);
  return repo.fetchPantryItems();
});

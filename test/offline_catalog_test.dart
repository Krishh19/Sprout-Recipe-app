import 'package:flutter_test/flutter_test.dart';
import 'package:sprout/repositories/recipe_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('the full bundled catalog supports browsing, lookup and pantry ranking without Supabase', () async {
    final repo = RecipeRepository.bundled();
    final quick = await repo.fetchQuickRecipes();
    expect(quick, hasLength(12));
    expect(
      quick.every((r) => r.totalTimeMins >= 12 && r.totalTimeMins <= 30),
      isTrue,
    );
    final all = await repo.searchRecipes(query: '', pageSize: 5000);
    expect(all, hasLength(4225));
    expect(all.map((r) => r.id).toSet(), hasLength(4225));
    expect(all.map((r) => r.imageUrl).toSet(), hasLength(3500));
    expect(
      all.every(
        (r) =>
            r.instructions.isNotEmpty &&
            r.ingredients.isNotEmpty &&
            r.imageUrl!.startsWith('https://ik.imagekit.io/'),
      ),
      isTrue,
    );
    final second = await repo.searchRecipes(query: '', page: 1, pageSize: 10);
    expect(second.first.id, all[10].id);
    expect((await repo.fetchRecipeById(second.first.id))?.title, all[10].title);
    final matches = await repo.matchRecipes(
      userIngredients: ['tomato', 'paneer'],
      staples: ['salt', 'water', 'oil'],
    );
    expect(matches, isNotEmpty);
    expect(matches.first.matchedIngredients, isNotEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));
}

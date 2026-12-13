import '../models/recipe.dart';

enum DietaryRestriction {
  gluten('Gluten-Free'),
  dairy('Dairy-Free'),
  nuts('Nut-Free'),
  sodium('Low Sodium');

  final String label;
  const DietaryRestriction(this.label);

  static Set<DietaryRestriction> fromPreferences(
    Iterable<String> preferences,
  ) => values
      .where((restriction) => preferences.contains(restriction.label))
      .toSet();
}

typedef DietaryFinding = ({
  DietaryRestriction restriction,
  String ingredient,
  bool conflict,
});

class DietaryRestrictions {
  static final _gluten = RegExp(
    r'\b(wheat(?!\s+grass)|wholewheat|barley|rye|spelt|triticale|semolina|durum|malt|maida|atta|seitan|farro|bulgur|suji|sooji|rava|couscous)\b',
  );
  static final _dairy = RegExp(
    r'\b(milk|buttermilk|butter|cheese|cream|whey|casein(?:ate)?|lactose|curd|yog[hu]urt|ghee|paneer|khoya|mawa|malai|kefir|yoghurt|yogurt)\b',
  );
  static final _plantDairy = RegExp(
    r'\b(coconut|almond|oat|soy|soya|rice|cashew|hemp|pea|plant)\s+(milk|cream|yogurt|yoghurt|cheese)\b'
    r'|\b(peanut|almond|cashew|cocoa|apple|nut|sunflower|seed)\s+butter\b'
    r'|\bcream\s+(of\s+tartar|of\s+wheat|style\s+corn)\b',
  );
  static final _nuts = RegExp(
    r'\b(peanuts?|groundnuts?|almonds?|cashews?|walnuts?|pecans?|pistachios?|hazelnuts?|'
    r'macadamias?(?:\s+nuts?)?|brazil\s+nuts?|pine\s+nuts?|kaju|badam|akhrot|pista|moongfali|'
    r'tree\s+nuts?|mixed\s+nuts?|nut\s+butter|satay|marzipan|praline)\b',
  );
  static final _sodium = RegExp(
    r'\b(salt(?:ed)?(?!\s+free)|sodium|msg|baking\s+soda|baking\s+powder|soy\s+sauce|'
    r'fish\s+sauce|stock\s+cube|bouillon|pickles?|bacon|ham|sausage|brine)\b',
  );
  static final _glutenReview = RegExp(
    r'\b(oats?|flour|bread|breadcrumbs?|pasta|noodles?|tortillas?|soy\s+sauce|beer|'
    r'gravy|stock|chapati|roti|naan|seitan|crackers?|biscuit|hing|asafoetida)\b',
  );
  static final _dairyReview = RegExp(
    r'\b(margarine|chocolate|custard|sauce|seasoning|marinade|bread|pesto|dessert)\b',
  );
  static final _nutReview = RegExp(
    r'\b(nuts?|pesto|sauce|granola|trail\s+mix|chocolate|nougat|extract|seed\s+mix)\b',
  );

  static List<DietaryFinding> recipe(
    Recipe recipe,
    Set<DietaryRestriction> restrictions,
  ) => check(
    recipe.ingredients.isEmpty ? recipe.cleanedIngredients : recipe.ingredients,
    restrictions,
  );

  static bool hasConflict(
    Recipe recipe,
    Set<DietaryRestriction> restrictions,
  ) =>
      restrictions.isNotEmpty &&
      DietaryRestrictions.recipe(
        recipe,
        restrictions,
      ).any((finding) => finding.conflict);

  static List<DietaryFinding> check(
    Iterable<String> ingredients,
    Set<DietaryRestriction> restrictions,
  ) {
    if (restrictions.isEmpty) return const [];
    final findings = <DietaryFinding>{};
    for (final ingredient in ingredients) {
      final normalized = ingredient.toLowerCase().replaceAll(
        RegExp(r'[-‐‑–—]'),
        ' ',
      );
      final dairyText = normalized.replaceAll(_plantDairy, ' ');
      for (final restriction in restrictions) {
        final direct = switch (restriction) {
          DietaryRestriction.gluten => _gluten.hasMatch(normalized),
          DietaryRestriction.dairy => _dairy.hasMatch(dairyText),
          DietaryRestriction.nuts => _nuts.hasMatch(normalized),
          DietaryRestriction.sodium => false,
        };
        final needsLabel = switch (restriction) {
          DietaryRestriction.gluten =>
            _glutenReview.hasMatch(normalized) &&
                !normalized.contains('gluten free') &&
                !RegExp(
                  r'\b(rice|besan|chickpea|almond|coconut|millet|corn)\s+flour\b',
                ).hasMatch(normalized),
          DietaryRestriction.dairy => _dairyReview.hasMatch(dairyText),
          DietaryRestriction.nuts => _nutReview.hasMatch(normalized),
          DietaryRestriction.sodium => _sodium.hasMatch(normalized),
        };
        if (direct || needsLabel) {
          final declaredFree = switch (restriction) {
            DietaryRestriction.gluten => normalized.contains('gluten free'),
            DietaryRestriction.dairy =>
              normalized.contains('dairy free') ||
                  normalized.contains('vegan '),
            DietaryRestriction.nuts => normalized.contains('nut free'),
            DietaryRestriction.sodium => false,
          };
          findings.add((
            restriction: restriction,
            ingredient: ingredient,
            conflict: direct && !declaredFree,
          ));
        }
      }
    }
    return findings.toList();
  }
}

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_client.dart';
import '../models/nutrition_info.dart';
import '../models/substitution_model.dart';

/// Optional legacy endpoints for nutrition and substitutions.
class SproutAiService {
  static final SproutAiService _instance = SproutAiService._internal();
  factory SproutAiService() => _instance;
  SproutAiService._internal();

  SupabaseClient? get _client => SupabaseService.optionalClient;

  /// Calculates nutritional breakdown per serving via Supabase Edge Function 'sprout-ai'.
  Future<NutritionInfo?> getNutrition({
    required String title,
    required String cuisine,
    required int servings,
    required List<String> ingredients,
  }) async {
    final client = _client;
    if (client == null) return null;

    try {
      final response = await client.functions.invoke(
        'sprout-ai',
        body: {
          'task': 'nutrition',
          'data': {
            'title': title,
            'cuisine': cuisine,
            'servings': servings,
            'ingredients': ingredients,
          },
        },
      ).timeout(const Duration(seconds: 20));

      final data = response.data;
      if (data != null && data is Map<String, dynamic>) {
        if (data['success'] == true && data['data'] != null) {
          final nutritionMap = data['data'] as Map<String, dynamic>;
          return NutritionInfo.fromJson({
            ...nutritionMap,
            'is_ai_estimated': true,
          });
        }
      }
    } catch (e) {
      debugPrint('SproutAiService.getNutrition edge function warning: $e');
    }
    return null;
  }

  /// Recommends culinary substitutions for missing ingredients via Supabase Edge Function 'sprout-ai'.
  Future<List<SubstitutionModel>?> getSubstitutions({
    required String recipeTitle,
    required List<String> missingIngredients,
  }) async {
    final client = _client;
    if (client == null) return null;

    try {
      final response = await client.functions.invoke(
        'sprout-ai',
        body: {
          'task': 'substitutions',
          'data': {
            'recipe_title': recipeTitle,
            'missing_ingredients': missingIngredients,
          },
        },
      ).timeout(const Duration(seconds: 20));

      final data = response.data;
      if (data != null && data is Map<String, dynamic>) {
        if (data['success'] == true && data['data'] != null) {
          final payload = data['data'] as Map<String, dynamic>;
          final list = payload['substitutions'] as List?;
          if (list != null) {
            return list
                .whereType<Map<String, dynamic>>()
                .map((m) => SubstitutionModel.fromJson(m))
                .toList();
          }
        }
      }
    } catch (e) {
      debugPrint('SproutAiService.getSubstitutions edge function warning: $e');
    }
    return null;
  }
}

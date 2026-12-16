import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/recipe.dart';
import 'kitchen_ai.dart';

class RecipeTranslationService {
  static final RecipeTranslationService _instance =
      RecipeTranslationService._internal();
  factory RecipeTranslationService() => _instance;
  RecipeTranslationService._internal();

  // In-memory cache for fast, zero-latency repeated toggles
  final Map<String, Recipe> _recipeCache = {};

  /// Detects if the given text contains Devanagari (Hindi) script characters.
  static bool isHindi(String? text) {
    if (text == null || text.trim().isEmpty) return false;
    return RegExp(r'[\u0900-\u097F]').hasMatch(text);
  }

  /// Detects if a recipe is primarily in Hindi.
  static bool isRecipeHindi(Recipe recipe) {
    if (isHindi(recipe.title)) return true;
    if (recipe.instructions.isNotEmpty && isHindi(recipe.instructions.first)) {
      return true;
    }
    if (recipe.description.isNotEmpty && isHindi(recipe.description)) {
      return true;
    }
    return false;
  }

  /// Extracts clean English title if the title is bilingual (e.g. "मशरूम पसंदा रेसिपी - Mushroom Pasanda").
  static String? extractBilingualEnglishTitle(String title) {
    // Check for " - English Title" or " : English Title"
    final sepMatch = RegExp(r'[-–—:]\s*([A-Za-z0-9\s&]+)').firstMatch(title);
    if (sepMatch != null) {
      final eng = sepMatch.group(1)?.trim();
      if (eng != null && eng.length > 2 && !isHindi(eng)) {
        return eng
            .replaceAll(
              RegExp(r'\s*\(\s*In\s+Hindi\s*\)', caseSensitive: false),
              '',
            )
            .trim();
      }
    }

    // Check for "( English Title )"
    final parenMatch = RegExp(r'\(([A-Za-z0-9\s&]+)\)').firstMatch(title);
    if (parenMatch != null) {
      final eng = parenMatch.group(1)?.trim();
      if (eng != null &&
          !eng.toLowerCase().contains('in hindi') &&
          !isHindi(eng)) {
        return eng.trim();
      }
    }

    return null;
  }

  Future<Recipe> translateRecipe(
    Recipe recipe, {
    required String targetLanguage,
  }) async {
    if (!{'hi', 'en'}.contains(targetLanguage)) {
      throw ArgumentError.value(targetLanguage);
    }
    if (isRecipeHindi(recipe) == (targetLanguage == 'hi')) return recipe;
    final data = {
      'title': recipe.title,
      'description': recipe.description,
      'ingredients': recipe.ingredients,
      'instructions': recipe.instructions,
      'target_language': targetLanguage,
    };
    final cacheKey = 'sprout_translation_v1_${recipe.id}_$targetLanguage';
    final signature = jsonEncode(data);
    final memoryKey = '${recipe.id}:$signature';
    final hit = _recipeCache[memoryKey];
    if (hit != null) return hit;
    Recipe decode(Map<String, dynamic> map) {
      final ingredients = List<String>.from(map['ingredients'] as List);
      final steps = List<String>.from(map['instructions'] as List);
      if (ingredients.length != recipe.ingredients.length ||
          steps.length != recipe.instructions.length) {
        throw const KitchenAiError('Incomplete translation. Please retry.');
      }
      return recipe.copyWith(
        title: map['title'] as String,
        description: map['description'] as String,
        ingredients: ingredients,
        instructions: steps,
      );
    }

    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(cacheKey);
      if (saved != null) {
        final entry = jsonDecode(saved);
        if (entry['source'] == signature) {
          return _recipeCache[memoryKey] = decode(entry['translated']);
        }
      }
    } catch (_) {
      /* A corrupt cache entry should not prevent a fresh translation. */
    }
    final translated = await KitchenAi.request('translate', data);
    final result = decode(translated);
    _recipeCache[memoryKey] = result;
    try {
      await prefs?.setString(
        cacheKey,
        jsonEncode({'source': signature, 'translated': translated}),
      );
    } catch (_) {
      /* The successful translation is still available in memory. */
    }
    return result;
  }

  /// Extracts action titles for Hindi cooking instructions.
  static String getHindiActionTitle(String rawInstruction) {
    var text = rawInstruction.trim();
    if (text.isEmpty) return 'विधि चरण';

    // Remove leading numbering
    text = text
        .replaceFirst(RegExp(r'^(?:स्टेप\s*\d+[:\.\-]?\s*|\d+[\.\)\-]\s*)'), '')
        .trim();
    // Remove introductory clauses like "बनाने के लिए सबसे पहले "
    text = text
        .replaceFirst(
          RegExp(r'^(?:[^,]+?बनाने\s+के\s+लिए\s+(?:सबसे\s+पहले\s+)?,?\s*)'),
          '',
        )
        .trim();

    final lower = text.toLowerCase();

    if (lower.contains('तेल गरम') ||
        lower.contains('कढ़ाई') ||
        lower.contains('कढ़ाई') ||
        lower.contains('तवा गरम')) {
      if (lower.contains('तवा')) return 'तवा गरम करें';
      if (lower.contains('कढ़ाई') || lower.contains('कढ़ाई')) {
        return 'कढ़ाई में तेल गरम करें';
      }
      return 'तेल गरम करें';
    }

    if (lower.contains('उबालें') || lower.contains('उबाल')) {
      return 'पानी उबालें';
    }

    if (lower.contains('भूनें') ||
        lower.contains('भूने') ||
        lower.contains('साते')) {
      return 'मसाला भूनें';
    }

    if (lower.contains('पेस्ट') || lower.contains('पीस')) {
      return 'पेस्ट तैयार करें';
    }

    if (lower.contains('धीमी आंच') ||
        lower.contains('पकाएं') ||
        lower.contains('पकाए')) {
      return 'धीमी आंच पर पकाएं';
    }

    // Default: take first clause or up to 4 words
    final punctIdx = text.indexOf(RegExp(r'[\।\.\;\n]'));
    String phrase = punctIdx != -1 ? text.substring(0, punctIdx).trim() : text;
    final words = phrase.split(RegExp(r'\s+'));
    if (words.length > 4) {
      phrase = words.take(4).join(' ');
    }
    return phrase.isNotEmpty ? phrase : 'पकाने की विधि';
  }

  /// Extracts time in seconds from Hindi instruction text.
  static int extractHindiDurationSeconds(String text) {
    // 1. Check minutes in Hindi (e.g. "5 मिनट", "10 से 15 मिनट")
    final minRegExp = RegExp(r'(\d+)\s*(?:से\s*\d+\s*)?(?:मिनट|मिनट्स|मिनटों)');
    final minMatch = minRegExp.firstMatch(text);
    if (minMatch != null) {
      final mins = int.tryParse(minMatch.group(1) ?? '0') ?? 0;
      if (mins > 0) return mins * 60;
    }

    // 2. Check seconds in Hindi (e.g. "30 सेकंड")
    final secRegExp = RegExp(r'(\d+)\s*(?:सेकंड|सेकेंड)');
    final secMatch = secRegExp.firstMatch(text);
    if (secMatch != null) {
      final secs = int.tryParse(secMatch.group(1) ?? '0') ?? 0;
      if (secs > 0) return secs;
    }

    // 3. Check hours in Hindi (e.g. "1 घंटा", "2 घंटे")
    final hrRegExp = RegExp(r'(\d+)\s*(?:घंटा|घंटे|घंटो)');
    final hrMatch = hrRegExp.firstMatch(text);
    if (hrMatch != null) {
      final hrs = int.tryParse(hrMatch.group(1) ?? '0') ?? 0;
      if (hrs > 0) return hrs * 3600;
    }

    // 4. Smart step timer for preheating cookware in Hindi:
    // "कढ़ाई में तेल गरम करें", "तवा गरम करें", "तेल गरम करें" -> 2 minutes (120s -> 02:00)
    final lower = text.toLowerCase();
    if (RegExp(
      r'(?:कढ़ाई|कढ़ाई|तवा|पैन|पतीले|कुकर|तेल|घी|ओवन)\s*(?:में)?\s*(?:तेल\s*)?गरम\s*कर(?:ें|े)|तवे\s*को\s*गरम|गरम\s*कर(?:ें|े)|धीमी\s*आंच\s*पर\s*गरम',
    ).hasMatch(lower)) {
      return 120; // 02:00
    }

    return 0;
  }
}

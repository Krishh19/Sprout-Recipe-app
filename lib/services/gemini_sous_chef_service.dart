import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/config.dart';
import 'groq_service.dart';
import 'sprout_ai_service.dart';

class GeminiSousChefService {
  static final GeminiSousChefService _instance = GeminiSousChefService._internal();
  factory GeminiSousChefService() => _instance;
  GeminiSousChefService._internal();

  final List<String> _candidateModels = [
    'gemini-flash-lite-latest',
    'gemini-2.5-flash-lite',
    'gemini-2.5-flash',
  ];

  /// Cleans LLM output (strips think blocks, markdown formatting, quotes)
  /// so both TTS playback and the visual banner read cleanly.
  static String cleanSpokenResponse(String raw) {
    var cleaned = raw.replaceAll(
      RegExp(r'<think>[\s\S]*?</think>', caseSensitive: false),
      '',
    );
    cleaned = cleaned.replaceAll(RegExp(r'[\*\_\"\#`]+'), '');
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned;
  }

  /// Asks Chef Sprout a cooking question in the context of the current step and recipe.
  /// Routes through direct Gemini (when key present), Supabase Edge Function ('sprout-ai'),
  /// and GroqService so release builds work seamlessly without client API keys.
  Future<String?> askCookingQuestion({
    required String question,
    required String recipeTitle,
    required List<String> ingredients,
    required String currentStepText,
    required int stepNumber,
    bool isHindi = false,
  }) async {
    final trimmed = question.trim();
    if (trimmed.isEmpty) return null;

    final langInstruction = isHindi
        ? 'Reply naturally in everyday conversational Hindi (Devanagari script).'
        : 'Reply in clear, natural English.';

    final systemInstruction = '''
You are Chef Sprout, a warm, encouraging, and expert sous-chef helping a home cook in real time.
The cook is hands-free in the kitchen and needs immediate advice.

Context:
- Recipe: $recipeTitle
- Ingredients: ${ingredients.take(15).join(', ')}
- Current Step $stepNumber: $currentStepText

Instructions:
1. Answer directly and concisely in 1 to 2 spoken sentences (under 35 words maximum).
2. Be practical, friendly, and culinary-accurate.
3. Plain spoken text only. No markdown, no asterisks, no bullet points, no emojis.
4. $langInstruction
''';

    // 1. Primary path for standard release builds: Supabase Edge Function ('sprout-ai')
    // or direct Groq when GROQ_API_KEY is defined.
    if (AppConfig.geminiApiKey.trim().isEmpty) {
      final edgeAnswer = await SproutAiService().askChefSprout(
        messages: [
          {'role': 'system', 'content': systemInstruction},
          {'role': 'user', 'content': trimmed},
        ],
        temperature: 0.5,
        maxTokens: 160,
      );
      if (edgeAnswer != null && edgeAnswer.trim().isNotEmpty) {
        final clean = cleanSpokenResponse(edgeAnswer);
        if (clean.isNotEmpty) {
          debugPrint('GeminiSousChef (edge): $clean');
          return clean;
        }
      }

      if (GroqService().isAvailable) {
        final groqAnswer = await GroqService().chatCompletion(
          messages: [
            {'role': 'system', 'content': systemInstruction},
            {'role': 'user', 'content': trimmed},
          ],
          temperature: 0.5,
          maxTokens: 160,
        );
        if (groqAnswer != null && groqAnswer.trim().isNotEmpty) {
          final clean = cleanSpokenResponse(groqAnswer);
          if (clean.isNotEmpty) {
            debugPrint('GeminiSousChef (groq): $clean');
            return clean;
          }
        }
      }

      return null;
    }

    // 2. Direct Gemini path when GEMINI_API_KEY is explicitly configured via --dart-define
    final combinedPrompt = '$systemInstruction\nCook\'s question: "$trimmed"';
    for (final model in _candidateModels) {
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=${AppConfig.geminiApiKey}',
      );

      final payload = {
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': combinedPrompt}
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.6,
          'maxOutputTokens': 140,
        }
      };

      try {
        final response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        ).timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final candidates = data['candidates'] as List?;
          if (candidates != null && candidates.isNotEmpty) {
            final parts = candidates[0]['content']?['parts'] as List?;
            if (parts != null && parts.isNotEmpty) {
              final answer = parts[0]['text'] as String?;
              if (answer != null && answer.trim().isNotEmpty) {
                final clean = cleanSpokenResponse(answer);
                if (clean.isNotEmpty) {
                  debugPrint('GeminiSousChef ($model): $clean');
                  return clean;
                }
              }
            }
          }
        } else {
          debugPrint('GeminiSousChef ($model) HTTP ${response.statusCode}: ${response.body}');
        }
      } catch (e) {
        debugPrint('GeminiSousChef ($model) error: $e');
      }
    }

    // 3. Fallback to Supabase Edge Function if direct Gemini key failed or hit quota
    final fallbackEdge = await SproutAiService().askChefSprout(
      messages: [
        {'role': 'system', 'content': systemInstruction},
        {'role': 'user', 'content': trimmed},
      ],
      temperature: 0.5,
      maxTokens: 160,
    );
    if (fallbackEdge != null && fallbackEdge.trim().isNotEmpty) {
      final clean = cleanSpokenResponse(fallbackEdge);
      if (clean.isNotEmpty) return clean;
    }

    return null;
  }
}

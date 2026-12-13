import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sprout/design/theme.dart';
import 'package:sprout/models/recipe.dart';
import 'package:sprout/repositories/saved_repository.dart';
import 'package:sprout/services/gemini_sous_chef_service.dart';
import 'package:sprout/services/voice_cooking_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Ask Sprout Voice & Response Sanitization Tests', () {
    test('parseCommand routes full questions containing command keywords as question', () {
      expect(
        VoiceCookingService.parseCommand('how long should I set the timer'),
        VoiceCookingCommand.question,
      );
      expect(
        VoiceCookingService.parseCommand('what is the next step for this curry'),
        VoiceCookingCommand.question,
      );
      expect(
        VoiceCookingService.parseCommand('can I stop stirring the sauce now'),
        VoiceCookingCommand.question,
      );
      expect(
        VoiceCookingService.parseCommand('should I continue cooking on low flame'),
        VoiceCookingCommand.question,
      );

      // Preserve short direct commands and "what now"
      expect(VoiceCookingService.parseCommand('what now'), VoiceCookingCommand.read);
      expect(VoiceCookingService.parseCommand('start timer'), VoiceCookingCommand.timer);
      expect(VoiceCookingService.parseCommand('next step'), VoiceCookingCommand.next);
      expect(VoiceCookingService.parseCommand('stop timer'), VoiceCookingCommand.stop);
    });

    test('cleanSpokenResponse strips Qwen <think> blocks and markdown', () {
      const raw = '<think>Reasoning about butter replacement...</think> **Yes**, you can use *ghee* instead of butter! Use a `1:1` ratio.';
      expect(
        GeminiSousChefService.cleanSpokenResponse(raw),
        'Yes, you can use ghee instead of butter! Use a 1:1 ratio.',
      );
    });

    test('stopMicForTts keeps session active so TTS completion resumes hands-free', () async {
      final service = VoiceCookingService();
      await service.stopListening();
      expect(service.isSessionActive, isFalse);

      // Simulate active session interrupted by TTS
      await service.startListening(onCommand: (_, _) {});
      expect(service.isSessionActive, isTrue);

      await service.stopMicForTts();
      expect(service.isListening, isFalse);
      expect(service.isSessionActive, isTrue);

      await service.stopListening();
      expect(service.isSessionActive, isFalse);
    });
  });

  group('Sproutguide2 Audit Fixes Verification', () {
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

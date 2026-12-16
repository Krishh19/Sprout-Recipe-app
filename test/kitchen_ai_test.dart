import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:sprout/features/profile/widgets/gemini_settings.dart';
import 'package:sprout/repositories/scanner_repository.dart';
import 'package:sprout/repositories/recipe_repository.dart';
import 'package:sprout/services/recipe_translation_service.dart';
import 'package:sprout/services/kitchen_ai.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('sprout/kitchen');
  const key = 'sample-test-key-for-this-test-only-12345678';
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'signKitchenRequest');
          return {'signature': 'test-proof'};
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );
  test(
    'shared mode signs only the payload and sends no personal key',
    () async {
      final bytes = await rootBundle.load('assets/ingredients/tomato.webp');
      final mock = MockClient((request) async {
        expect(request.url.host, 'sprout-kitchen-ai.vercel.app');
        expect(request.headers.containsKey('Authorization'), false);
        expect(request.headers.containsKey('x-goog-api-key'), false);
        final envelope = jsonDecode(request.body);
        expect(envelope['proof']['signature'], 'test-proof');
        expect(
          jsonDecode(envelope['payload'])['data']['mime_type'],
          'image/webp',
        );
        return http.Response(
          '{"ingredients":["Tomato","tomato","salt","carrot"]}',
          200,
        );
      });
      expect(
        await http.runWithClient(
          () => ScannerRepository().analyzeImageWithGemini(
            bytes.buffer.asUint8List(),
          ),
          () => mock,
        ),
        ['tomato', 'carrot'],
      );
    },
  );
  test('personal key goes to Google only and can be removed', () async {
    int calls = 0;
    final mock = MockClient((request) async {
      calls++;
      expect(request.url.host, 'generativelanguage.googleapis.com');
      expect(request.headers['x-goog-api-key'], key);
      expect(request.url.toString(), isNot(contains(key)));
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode({
            'models': [
              for (final id in ['gemini-3.5-flash-lite'])
                {
                  'name': 'models/$id',
                  'supportedGenerationMethods': ['generateContent'],
                },
            ],
          }),
          200,
        );
      }
      expect(
        request.url.path,
        '/v1beta/models/gemini-3.5-flash-lite:generateContent',
      );
      final parts = jsonDecode(request.body)['contents'][0]['parts'] as List;
      expect(parts.last['inlineData']['data'], base64Encode(Uint8List(32)));
      return http.Response(
        jsonEncode({
          'candidates': [
            {
              'finishReason': 'STOP',
              'content': {
                'parts': [
                  {'text': '{"ingredients":["tomato"]}'},
                ],
              },
            },
          ],
        }),
        200,
      );
    });
    await http.runWithClient(() async {
      await KitchenAi.save(key);
      expect(await KitchenAi.ending, '5678');
      expect(await ScannerRepository().analyzeImageWithGemini(Uint8List(32)), [
        'tomato',
      ]);
      await KitchenAi.remove();
      expect(await KitchenAi.ending, isNull);
    }, () => mock);
    expect(calls, 2);
  });
  test('rejected replacement and exhausted quota never silently switch to shared mode', () async {
    FlutterSecureStorage.setMockInitialValues({
      'sprout_gemini_personal_v1': key,
    });
    int calls = 0;
    await http.runWithClient(
      () async {
        await expectLater(
          KitchenAi.save('bad-replacement-which-looks-like-a-key'),
          throwsA(isA<KitchenAiError>()),
        );
        expect(await KitchenAi.ending, '5678');
        await expectLater(
          KitchenAi.request('vision', {}),
          throwsA(isA<KitchenAiError>()),
        );
      },
      () => MockClient((r) async {
        calls++;
        expect(r.url.host, 'generativelanguage.googleapis.com');
        return http.Response('{}', r.method == 'GET' ? 403 : 429);
      }),
    );
    expect(calls, 2);
  });
  testWidgets('Profile guide never reveals an existing personal key', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'sprout_gemini_personal_v1': key,
    });
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: GeminiSettings())),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('5678'), findsOneWidget);
    await tester.tap(find.text('Manage key'));
    await tester.pumpAndSettle();
    expect(find.text('How to get a key'), findsOneWidget);
    expect(find.text('Open Google AI Studio'), findsOneWidget);
    expect(find.textContaining(key), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).obscureText,
      isTrue,
    );
    await tester.tap(find.text('Remove key'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Shared allowance'), findsOneWidget);
  });
  test(
    'successful translations retain step alignment and are reused',
    () async {
      final source = RecipeRepository.fallbackRecipes.first;
      int calls = 0;
      final mock = MockClient((request) async {
        calls++;
        final Map<String, dynamic> data = jsonDecode(
          jsonDecode(request.body)['payload'],
        )['data'];
        data['title'] = 'सब्ज़ी';
        return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
      });
      await http.runWithClient(() async {
        for (int i = 0; i < 2; i++) {
          final r = await RecipeTranslationService().translateRecipe(
            source,
            targetLanguage: 'hi',
          );
          expect(r.title, 'सब्ज़ी');
          expect(r.instructions.length, source.instructions.length);
        }
      }, () => mock);
      expect(calls, 1);
    },
  );
}

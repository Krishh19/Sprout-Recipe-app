import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sprout/repositories/scanner_repository.dart';
import 'package:sprout/services/kitchen_ai.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'unverified devices do not send photos and get a personal-key option',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      await expectLater(
        ScannerRepository().analyzeImageWithGemini(Uint8List(50)),
        throwsA(
          isA<KitchenAiError>().having(
            (e) => e.message,
            'message',
            contains('Profile'),
          ),
        ),
      );
    },
  );
}

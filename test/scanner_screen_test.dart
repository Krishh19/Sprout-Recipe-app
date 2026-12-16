import 'dart:typed_data';
import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:sprout/providers/app_providers.dart';
import 'package:sprout/repositories/scanner_repository.dart';
import 'package:sprout/services/kitchen_ai.dart';
import 'package:sprout/design/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprout/features/main_shell_screen.dart';
import 'package:sprout/features/scanner/scanner_screen.dart';
import 'package:sprout/features/scanner/widgets/scanner_viewfinder.dart';

void main() {
  testWidgets('ScannerScreen mounts and renders without errors', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: ScannerScreen())),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('How it works?'), findsOneWidget);
  });

  testWidgets(
    'MainShellScreen switches to ScannerScreen without element lifecycle error',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: MainShellScreen(initialIndex: 0)),
        ),
      );

      await tester.pump();

      // Tap detached scan button
      await tester.tap(find.byKey(const Key('scan-fab')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('How it works?'), findsOneWidget);
    },
  );

  testWidgets(
    'ScannerHeroHeader displays scan headline and mascot in idle state',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400); // ~412x915 dp
      tester.view.devicePixelRatio = 2.625;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: ScannerScreen())),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Scan your groceries'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName.endsWith('sprout_scan.webp'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Use a photo or barcode'), findsOneWidget);
    },
  );

  testWidgets(
    'ScannerViewfinder renders analyzing animation without duplicate labels without error',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ScannerViewfinder(isAnalyzing: true)),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.byType(ScannerViewfinder), findsOneWidget);
    },
  );

  testWidgets('Dark scanner can retry the same photo after a timeout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final picker = _PhotoPicker();
    final repo = _RetryRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [scannerRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: SproutTheme.darkTheme,
          home: ScannerScreen(picker: picker),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Gallery'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Finding ingredients…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.ensureVisible(find.text('Retry scan'));
    await tester.tap(find.text('Retry scan'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    expect(picker.calls, 1);
    expect(repo.calls, 2);
    expect(find.textContaining('Tomato', findRichText: true), findsWidgets);
  });
}

class _PhotoPicker implements ImagePicker {
  int calls = 0;
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    calls++;
    return XFile.fromData(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RetryRepository extends ScannerRepository {
  int calls = 0;
  @override
  Future<List<String>> analyzeImageWithGemini(Uint8List imageBytes) async {
    calls++;
    await Future<void>.delayed(const Duration(seconds: 1));
    if (calls == 1) throw const KitchenAiError('Scan timed out');
    return ['tomato'];
  }
}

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
    'ScannerHeroHeader displays exact 2-line headline and mascot in idle state',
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

      expect(find.text('What\'s in your'), findsOneWidget);
      expect(find.text('kitchen today?'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName.endsWith('sprout_scan.webp'),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Take a photo or add ingredients'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'ScannerViewfinder renders analyzing animation and status pill without error',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ScannerViewfinder(isAnalyzing: true)),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Analyzing ingredients with AI...'), findsOneWidget);
      expect(find.byType(ScannerViewfinder), findsOneWidget);
    },
  );
}

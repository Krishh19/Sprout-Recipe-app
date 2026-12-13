import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showcaseview/showcaseview.dart';
import 'package:sprout/design/components/sprout_glass_nav.dart';
import 'package:sprout/features/profile/widgets/daily_macro_budget_card.dart';
import 'package:sprout/services/notification_service.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  test('reminders roll over at dinner time and across Saturday', () {
    final now = tz.TZDateTime(tz.UTC, 2026, 12, 12, 18, 30);
    expect(
      nextReminder(now, weekly: false),
      tz.TZDateTime(tz.UTC, 2026, 12, 13, 18, 30),
    );
    expect(
      nextReminder(now, weekly: true),
      tz.TZDateTime(tz.UTC, 2026, 12, 19, 10),
    );
  });
  testWidgets(
    'glass controls remain separate throughout collapse and tap to expand',
    (tester) async {
      final collapsed = ValueNotifier(false);
      await tester.binding.setSurfaceSize(const Size(320, 650));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          child: ShowCaseWidget(
            builder: (_) => MaterialApp(
              home: Scaffold(
                bottomNavigationBar: SproutGlassNav(
                  currentIndex: 4,
                  isCollapsed: collapsed,
                  onIndexChanged: (_) {},
                  onScanTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      final bar = find.byKey(const Key('navigation-pill'));
      final fab = find.byKey(const Key('scan-fab'));
      expect(tester.getRect(bar), const Rect.fromLTWH(16, 580, 288, 58));
      expect(tester.getRect(fab), const Rect.fromLTWH(246, 510, 58, 58));
      expect(find.byType(Text), findsNothing);
      collapsed.value = true;
      for (int i = 0; i < 2; i++) {
        await tester.pump();
        for (int frame = 0; frame < 20; frame++) {
          await tester.pump(const Duration(milliseconds: 14));
          expect(tester.getRect(bar).overlaps(tester.getRect(fab)), false);
          expect(tester.takeException(), isNull);
        }
        if (i == 0) {
          expect(tester.getRect(bar), const Rect.fromLTWH(16, 580, 58, 58));
          expect(tester.getRect(fab).top, 580);
          await tester.tap(bar);
          expect(collapsed.value, false);
        }
      }
      expect(tester.getSize(bar).width, 288);
    },
  );
  testWidgets('calorie editor saves only confirmed changes', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: DailyMacroBudgetCard(cookHistory: [])),
      ),
    );
    await tester.pumpAndSettle();
    for (final confirm in [false, true]) {
      await tester.tap(find.byTooltip('Goal: 2000 kcal'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add 100 kcal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(confirm ? 'Save goal' : 'Cancel'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getInt('sprout_daily_calorie_target'),
        confirm ? 2100 : null,
      );
    }
  });
}

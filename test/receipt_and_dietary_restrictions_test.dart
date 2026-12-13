import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sprout/core/dietary_restrictions.dart';
import 'package:sprout/core/receipt_parser.dart';
import 'package:sprout/repositories/pantry_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('receipt parser keeps item quantities and skips payment and totals', () {
    expect(ReceiptParser.parse([
      '2 x Apples ₹120.00',
      '1.25 kg Brown Rice 135.50',
      '003914 SPINACH 35.00 A',
      'CGST 6.00',
      'GRAND TOTAL ₹296.50',
      'VISA 296.50',
      'CARD 1234 296.50',
    ]), [
      (name: 'Apples', quantity: '2 items'),
      (name: 'Brown Rice', quantity: '1.25 kg'),
      (name: 'SPINACH', quantity: '1 item'),
    ]);
  });

  test('saving purchases adds compatible amounts and retains custom expiry', () async {
    SharedPreferences.setMockInitialValues({});
    final pantry = PantryRepository();
    await pantry.addPurchases([(name: 'rice', quantity: '1 kg')]);
    await pantry.updateItemExpiry('rice', DateTime(2028, 1, 2));
    await pantry.addPurchases([
      (name: 'Rice', quantity: '0.5 kg'),
      (name: 'Tomatoes', quantity: '2 pcs'),
    ]);
    final items = await pantry.fetchPantryItems();
    expect(items.first.quantity, '1.5 kg');
    expect(items.first.expiresAt, DateTime(2028, 1, 2));
    expect(items.first.expiryEstimated, isFalse);
    expect(items.last.name, 'tomatoes');
  });

  test('ingredient findings distinguish conflicts from label checks', () {
    final findings = DietaryRestrictions.check([
      'whole wheat flour',
      'whey powder',
      'peanut butter',
      'coconut milk',
      'soy sauce',
      'oats',
      'sea salt',
    ], DietaryRestriction.values.toSet());
    final conflicts = findings.where((finding) => finding.conflict);
    expect(conflicts.map((finding) => finding.ingredient),
        unorderedEquals(['whole wheat flour', 'whey powder', 'peanut butter']));
    expect(findings.any((finding) => finding.ingredient == 'coconut milk'), isFalse);
    expect(findings.any((finding) =>
        finding.ingredient == 'soy sauce' &&
        finding.restriction == DietaryRestriction.gluten && !finding.conflict), isTrue);
    expect(findings.any((finding) =>
        finding.ingredient == 'sea salt' &&
        finding.restriction == DietaryRestriction.sodium && !finding.conflict), isTrue);
  });
}

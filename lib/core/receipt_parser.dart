typedef ReceiptItem = ({String name, String quantity});

class ReceiptParser {
  static final _price = RegExp(
    r'\s+(?:(?:₹|Rs\.?|INR|USD|\$|€|£)\s*)?\d[\d,.]*[.,]\d{2}(?:\s*[A-Z])?$',
    caseSensitive: false,
  );
  static final _quantity = RegExp(
    r'^([1-9]\d{0,3}(?:[.,]\d+)?)\s*(?:(kg|g|ml|l|pc|pcs|ct|ea)\s+|[x×]\s*)',
    caseSensitive: false,
  );
  static final _metadata = RegExp(
    r'^(?:(?:grand\s+|sub\s*|item\s+)?total|bal(?:ance)?\s+due|cash|change|'
    r'card|credit|debit|visa|mastercard|upi|payment|paid|round\s*off|'
    r'(?:c|s|i)?gst|vat|tax|discount|savings?|coupon|tip|service\s+charge|'
    r'amount|qty|quantity|price|invoice|receipt|date|time|bill|'
    r'thank\s+you|loyalty|member|points|tender|auth|transaction|terminal)\b',
    caseSensitive: false,
  );

  static List<ReceiptItem> parse(Iterable<String> lines) {
    final items = <ReceiptItem>[];
    for (final input in lines) {
      final line = input.trim().replaceAll(RegExp(r'\s+'), ' ');
      final price = _price.firstMatch(line);
      if (price == null || _metadata.hasMatch(line)) continue;

      var name = line.substring(0, price.start).trim();
      name = name.replaceFirst(RegExp(r'^\d{5,}\s+'), '');
      var quantity = '1 item';
      final recognized = _quantity.firstMatch(name);
      if (recognized != null) {
        final amount = recognized[1]!.replaceAll(',', '.');
        final unit = recognized[2]?.toLowerCase() ?? 'items';
        quantity = '$amount $unit';
        name = name.substring(recognized.end).trim();
      }
      if (name.length < 2 ||
          name.length > 65 ||
          _metadata.hasMatch(name) ||
          !RegExp(r'[A-Za-zÀ-ɏ]', unicode: true).hasMatch(name)) {
        continue;
      }
      items.add((name: name, quantity: quantity));
    }
    return items;
  }

  /// Combine purchases with a compatible pantry unit and preserve free-form quantities.
  static String addQuantity(String stored, String purchase) {
    final measure = RegExp(r'^(\d+(?:\.\d+)?)\s*(.*)$');
    final previous = measure.firstMatch(stored.trim());
    final next = measure.firstMatch(purchase.trim());
    if (previous == null || next == null) return '$stored + $purchase';
    String unit(Match match) => switch (match[2]!.trim().toLowerCase()) {
      '' || 'item' || 'items' || 'pc' || 'pcs' || 'ct' || 'ea' => 'items',
      final unit => unit,
    };
    if (unit(previous) != unit(next)) return '$stored + $purchase';
    final sum = double.parse(previous[1]!) + double.parse(next[1]!);
    final count = sum.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
    return '$count ${unit(next)}';
  }
}

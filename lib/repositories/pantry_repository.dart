import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/receipt_parser.dart';
import '../models/pantry_item.dart';
import '../services/notification_service.dart';

/// Estimates realistic culinary shelf life (in days) and category
/// when ingredients are added or scanned into the user's digital pantry.
class ShelfLifeHelper {
  ShelfLifeHelper._();

  static int estimateShelfLifeDays(String rawName) {
    final name = rawName.toLowerCase().trim();

    if (_matchesAny(name, const [
      'chicken',
      'mutton',
      'lamb',
      'beef',
      'pork',
      'fish',
      'prawn',
      'shrimp',
      'salmon',
      'seafood',
      'meat',
      'keema',
    ])) {
      return 2;
    }

    if (_matchesAny(name, const [
      'coriander',
      'cilantro',
      'mint',
      'pudina',
      'spinach',
      'palak',
      'methi',
      'lettuce',
      'parsley',
      'basil',
      'curry leaves',
      'dill',
      'kale',
      'berries',
      'strawberry',
      'mushroom',
      'mushrooms',
      'sprouts',
    ])) {
      return 3;
    }

    if (_matchesAny(name, const [
      'paneer',
      'tofu',
      'milk',
      'cream',
      'malai',
      'curd',
      'yogurt',
      'dahi',
      'buttermilk',
      'bread',
      'batter',
      'dosa batter',
      'coconut milk',
    ])) {
      return 5;
    }

    if (_matchesAny(name, const [
      'tomato',
      'cucumber',
      'capsicum',
      'bell pepper',
      'broccoli',
      'cauliflower',
      'brinjal',
      'eggplant',
      'zucchini',
      'okra',
      'bhindi',
      'peas',
      'green chilli',
      'green chili',
      'avocado',
      'banana',
    ])) {
      return 7;
    }

    if (_matchesAny(name, const [
      'butter',
      'cheese',
      'egg',
      'eggs',
      'lemon',
      'lime',
      'carrot',
      'beetroot',
      'cabbage',
      'radish',
      'apple',
      'orange',
    ])) {
      return 14;
    }

    if (_matchesAny(name, const [
      'onion',
      'potato',
      'garlic',
      'ginger',
      'sweet potato',
      'pumpkin',
    ])) {
      return 21;
    }

    if (_matchesAny(name, const [
      'rice',
      'dal',
      'lentil',
      'pulses',
      'chickpea',
      'rajma',
      'kidney beans',
      'flour',
      'atta',
      'maida',
      'oats',
      'pasta',
      'macaroni',
      'noodles',
      'sugar',
      'salt',
      'oil',
      'ghee',
      'spice',
      'masala',
      'turmeric',
      'cumin',
      'jeera',
      'cardamom',
      'cinnamon',
      'pepper',
      'soya',
      'honey',
    ])) {
      return 180;
    }

    return 7;
  }

  static String estimateCategory(String rawName) {
    final days = estimateShelfLifeDays(rawName);
    if (days <= 3) return 'Fresh Herbs & Proteins';
    if (days <= 7) return 'Fresh Produce & Dairy';
    if (days <= 21) return 'Pantry Produce';
    return 'Dry Staples';
  }

  static bool _matchesAny(String text, List<String> keywords) {
    for (final k in keywords) {
      if (text == k || text.contains(k)) return true;
    }
    return false;
  }
}

/// Persists the user's pantry ingredients locally so Home can show
/// "You Can Make Now" without rescanning, and recipe detail can
/// split ingredients into "You have" / "You're missing".
class PantryRepository {
  static const String _key = 'sprout_pantry_items';

  static const String _staplesKey = 'sprout_pantry_staples';
  static const String _staplesEnabledKey = 'sprout_pantry_staples_enabled';

  static const List<String> defaultStaples = [
    'salt',
    'cooking oil',
    'turmeric powder',
    'red chilli powder',
    'cumin seeds',
    'mustard seeds',
    'garlic',
    'ginger',
    'onion',
  ];

  Future<List<String>> fetchPantry() async {
    return (await fetchPantryItems()).map((item) => item.name).toList();
  }

  Future<List<String>> fetchStaples() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_staplesKey);
      if (saved == null) {
        return List<String>.from(defaultStaples);
      }
      return saved;
    } catch (_) {
      return List<String>.from(defaultStaples);
    }
  }

  Future<bool> fetchStaplesEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_staplesEnabledKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> setStaplesEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_staplesEnabledKey, enabled);
    } catch (_) {}
  }

  Future<List<String>> saveStaples(List<String> items) async {
    final unique = <String>[];
    for (final item in items) {
      final normalized = item.trim().toLowerCase();
      if (normalized.isNotEmpty && !unique.contains(normalized)) {
        unique.add(normalized);
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_staplesKey, unique);
    } catch (_) {}
    return unique;
  }

  Future<List<String>> toggleStaple(String name) async {
    final current = await fetchStaples();
    final normalized = name.trim().toLowerCase();
    if (current.contains(normalized)) {
      current.remove(normalized);
    } else {
      current.add(normalized);
    }
    return saveStaples(current);
  }

  Future<List<String>> addStaple(String name) async {
    final current = await fetchStaples();
    return saveStaples([...current, name]);
  }

  Future<List<String>> resetStaples() async {
    return saveStaples(defaultStaples);
  }

  static const String _itemsKeyV2 = 'sprout_pantry_items_v2';
  Future<void> _pendingWrite = Future.value();

  PantryItem _newItem(String name, DateTime now) => PantryItem(
    id: name.replaceAll(' ', '_'),
    name: name,
    category: ShelfLifeHelper.estimateCategory(name),
    addedAt: now,
    expiresAt: now.add(
      Duration(days: ShelfLifeHelper.estimateShelfLifeDays(name)),
    ),
  );

  List<PantryItem> _read(SharedPreferences prefs) {
    final raw = prefs.getStringList(_itemsKeyV2);
    if (raw == null) {
      final now = DateTime.now();
      return (prefs.getStringList(_key) ?? [])
          .map((name) => name.trim().toLowerCase())
          .where((name) => name.isNotEmpty)
          .toSet()
          .map((name) => _newItem(name, now))
          .toList();
    }

    final items = <PantryItem>[];
    for (final row in raw) {
      try {
        final item = PantryItem.fromJson(jsonDecode(row));
        items.add(item);
      } on FormatException {
        // Retain the other records if a row is damaged.
      } on TypeError {
        // Retain the other records if a row is damaged.
      }
    }
    return items;
  }

  Future<List<PantryItem>> _mutate(
    List<PantryItem> Function(List<PantryItem>) update,
  ) {
    final write = _pendingWrite.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final items = update(_read(prefs));
      final saved = await prefs.setStringList(
        _itemsKeyV2,
        items.map((item) => jsonEncode(item.toJson())).toList(),
      );
      if (!saved) throw StateError('Could not save pantry');
      return items;
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }

  Future<List<PantryItem>> fetchPantryItems() async {
    await _pendingWrite;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!prefs.containsKey(_itemsKeyV2) && prefs.containsKey(_key)) {
        return await _mutate((items) => items);
      }
      return _read(prefs);
    } catch (_) {
      return [];
    }
  }

  Future<List<String>> addItems(List<String> names) async {
    final items = await _mutate((items) {
      final existing = items
          .map((item) => item.name.trim().toLowerCase())
          .toSet();
      final now = DateTime.now();
      for (final input in names) {
        final name = input.trim().toLowerCase();
        if (name.isNotEmpty && existing.add(name)) {
          items.add(_newItem(name, now));
        }
      }
      return items;
    });
    return items.map((item) => item.name).toList();
  }

  Future<List<String>> addPurchases(List<ReceiptItem> purchases) async {
    final items = await _mutate((items) {
      final now = DateTime.now();
      for (final purchase in purchases) {
        final name = purchase.name.trim().toLowerCase();
        final quantity = purchase.quantity.trim();
        if (name.isEmpty || quantity.isEmpty) continue;
        final index = items.indexWhere(
          (item) => item.name.toLowerCase() == name,
        );
        if (index < 0) {
          items.add(_newItem(name, now).copyWith(quantity: quantity));
        } else {
          final item = items[index];
          items[index] = item.copyWith(
            quantity: ReceiptParser.addQuantity(item.quantity, quantity),
          );
        }
      }
      return items;
    });
    return items.map((item) => item.name).toList();
  }

  Future<List<String>> removeItem(String name) async {
    final items = await _mutate(
      (items) => items
        ..removeWhere(
          (item) => item.name.toLowerCase() == name.trim().toLowerCase(),
        ),
    );
    return items.map((item) => item.name).toList();
  }

  Future<List<String>> clear() async {
    await _mutate((_) => []);
    return [];
  }

  Future<void> savePantryItems(List<PantryItem> items) async {
    await _mutate((_) => items);
  }

  Future<List<PantryItem>> addStructuredItem(PantryItem item) => _mutate(
    (items) => items
      ..removeWhere(
        (other) =>
            other.id == item.id ||
            other.name.toLowerCase() == item.name.toLowerCase(),
      )
      ..add(item),
  );

  Future<List<PantryItem>> removeStructuredItem(String id) =>
      _mutate((items) => items..removeWhere((item) => item.id == id));

  Future<List<PantryItem>> updateItemDetails(
    String id, {
    required String quantity,
    DateTime? expiresAt,
  }) => _mutate(
    (items) => [
      for (final item in items)
        if (item.id == id)
          item.copyWith(
            quantity: quantity,
            expiresAt: expiresAt,
            expiryEstimated: expiresAt == null ? item.expiryEstimated : false,
          )
        else
          item,
    ],
  );

  Future<List<PantryItem>> updateItemExpiry(String id, DateTime expiresAt) =>
      _mutate(
        (items) => [
          for (final item in items)
            if (item.id == id)
              item.copyWith(expiresAt: expiresAt, expiryEstimated: false)
            else
              item,
        ],
      );

  Future<List<PantryItem>> checkAndNotifyExpiringSoon() async {
    final current = await fetchPantryItems();
    final expiring = current
        .where((i) => i.freshness == PantryFreshness.expiringSoon)
        .toList();
    if (expiring.isNotEmpty) {
      await SproutNotificationService().showPantryExpiryAlert(
        expiringItems: expiring.map((i) => i.name).toList(),
      );
    }
    return expiring;
  }
}

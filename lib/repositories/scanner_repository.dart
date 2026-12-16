import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../services/kitchen_ai.dart';

class ScannerRepository {
  // Preset ingredient bundles retained for manual preset selection or testing
  static final Map<String, List<String>> presetBundles = {
    'Fresh Produce': ['tomato', 'onion', 'garlic', 'spinach', 'paneer'],
    'Quick Pantry': [
      'potatoes',
      'cumin seeds',
      'coriander powder',
      'turmeric powder',
    ],
    'Comfort Dal': ['toor dal', 'spinach', 'garlic', 'green chilli', 'ghee'],
    'Spicy Stir Fry': ['karela', 'onion', 'besan', 'amchur', 'cumin seeds'],
  };

  Future<List<String>> analyzeImageWithGemini(Uint8List imageBytes) async {
    if (imageBytes.length > 3000000) {
      throw const KitchenAiError('Choose a smaller image under 3 MB.');
    }
    final payload = await KitchenAi.request('vision', {
      'image_base64': base64Encode(imageBytes),
      'mime_type': _detectMimeType(imageBytes),
    });
    return (payload['ingredients'] as List)
        .whereType<String>()
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty && !_ignoredVisionStaples.contains(s))
        .toSet()
        .toList();
  }

  String _detectMimeType(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
      return 'image/jpeg';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  static const Set<String> _ignoredVisionStaples = {
    'water',
    'tap water',
    'hot water',
    'cold water',
    'drinking water',
    'ice',
    'salt',
    'oil',
  };
}

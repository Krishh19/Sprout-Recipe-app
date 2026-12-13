import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../core/receipt_parser.dart';

class ReceiptOcrService {
  const ReceiptOcrService();

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<List<ReceiptItem>> read(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final image = InputImage.fromFilePath(imagePath);
      final result = await recognizer.processImage(image);
      final lines = result.blocks.expand((block) => block.lines).toList()
        ..sort(
          (a, b) => a.boundingBox.center.dy.compareTo(b.boundingBox.center.dy),
        );

      // Item names and prices can be returned as separate columns.
      final rows = <List<TextLine>>[];
      for (final line in lines) {
        final previous = rows.isEmpty ? null : rows.last.first;
        if (previous != null &&
            (line.boundingBox.center.dy - previous.boundingBox.center.dy)
                    .abs() <
                previous.boundingBox.height * 0.45) {
          rows.last.add(line);
        } else {
          rows.add([line]);
        }
      }
      return ReceiptParser.parse(
        rows.map((row) {
          row.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
          return row.map((line) => line.text).join(' ');
        }),
      );
    } finally {
      await recognizer.close();
    }
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:sprout/design/food_image_helper.dart';

void main() {
  const image = 'https://ik.imagekit.io/9dzblrwme/recipe_images/dal.webp';
  test('ImageKit uses stable thumbnail, card and detail URLs', () {
    for (final (width, detail, expected) in [
      (240, false, 280),
      (380, false, 360),
      (800, true, 900),
    ]) {
      final url = FoodImageHelper.deliveryUrl(
        image,
        width: width,
        detail: detail,
      );
      expect(url, '$image?tr=w-$expected');
      expect(FoodImageHelper.deliveryUrl(url, width: 240, detail: false), url);
    }
  });
  test('other image sources and signed links are preserved', () {
    for (final url in ['https://example.org/photo.jpg', '$image?ik-s=abc']) {
      expect(FoodImageHelper.deliveryUrl(url, width: 300, detail: false), url);
    }
  });
}

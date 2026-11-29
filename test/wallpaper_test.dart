import 'package:flutter_test/flutter_test.dart';
import 'package:noirix/models/wallpaper.dart';

void main() {
  group('Wallpaper model', () {
    test('parses existing NOIRIX catalogue data and preserves display title', () {
      final wallpaper = Wallpaper.fromJson({
        'id': 105,
        'title': 'old-title',
        'category': 'Dark',
        'image': 'dark/Example Wallpaper.webp',
        'description': 'A test wallpaper',
      });
      expect(wallpaper.title, 'BMW');
      expect(wallpaper.category, 'Dark');
      expect(wallpaper.isTrending, isTrue);
      expect(
        wallpaper.imageUrl,
        'https://carnitro02-spec.github.io/Noirix/dark/Example%20Wallpaper.webp',
      );
    });

    test('keeps catalogue title when there is no legacy override', () {
      final wallpaper = Wallpaper.fromJson({
        'id': 409,
        'title': 'Iridescent Orb',
        'category': 'Abstract',
        'image': 'abstract/Iridescent Orb.jpg',
      });
      expect(wallpaper.title, 'Iridescent Orb');
      expect(wallpaper.isTrending, isFalse);
    });
  });
}

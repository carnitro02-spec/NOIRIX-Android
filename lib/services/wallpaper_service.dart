import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/wallpaper.dart';

class WallpaperService {
  static final Uri _catalogue = Uri.parse(
    'https://carnitro02-spec.github.io/Noirix/wallpapers.json',
  );

  Future<List<Wallpaper>> fetchWallpapers() async {
    final response = await http.get(_catalogue).timeout(
      const Duration(seconds: 25),
    );
    if (response.statusCode != 200) {
      throw Exception('Catalogue request failed: ${response.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) {
      throw const FormatException('Invalid wallpaper catalogue.');
    }
    final items = decoded
        .whereType<Map<String, dynamic>>()
        .map(Wallpaper.fromJson)
        .where((item) => item.image.isNotEmpty)
        .toList(growable: false);
    if (items.isEmpty) {
      throw const FormatException('No wallpapers found.');
    }
    return items;
  }
}

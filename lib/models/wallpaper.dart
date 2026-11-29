class Wallpaper {
  const Wallpaper({
    required this.id,
    required this.title,
    required this.category,
    required this.image,
    required this.description,
  });

  final int id;
  final String title;
  final String category;
  final String image;
  final String description;

  static const Map<int, String> _titleOverrides = {
    100: 'Silver Man', 101: 'Lion', 102: 'Tiger', 103: 'Thomas Shelby',
    104: 'Moon', 105: 'BMW', 106: 'Eagle', 107: 'Silver Tom',
    108: 'Focus', 109: 'Rose', 110: 'Silver Man', 111: 'Galaxy Car',
    112: 'Wolf', 113: 'Tom',
  };

  static const Set<int> _trendingIds = {100, 101, 105, 112};

  bool get isTrending => _trendingIds.contains(id);

  String get imageUrl {
    final path = image.split('/').map(Uri.encodeComponent).join('/');
    return 'https://carnitro02-spec.github.io/Noirix/' + path;
  }

  factory Wallpaper.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as num).toInt();
    final rawTitle = json['title'] as String? ?? 'Wallpaper';
    return Wallpaper(
      id: id,
      title: _titleOverrides[id] ?? rawTitle,
      category: json['category'] as String? ?? 'Other',
      image: json['image'] as String? ?? '',
      description: json['description'] as String? ?? '',
    );
  }
}

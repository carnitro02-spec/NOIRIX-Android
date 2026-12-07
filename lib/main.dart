import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'models/audience_age.dart';
import 'models/wallpaper.dart';
import 'services/wallpaper_service.dart';
import 'services/ads_service.dart';

const bg = Color(0xFF090711);
const panel = Color(0xFF110D1B);
const panel2 = Color(0xFF191226);
const purple = Color(0xFF9B5CFF);
const purpleLight = Color(0xFFBD91FF);
const border = Color(0xFF30213F);
const white = Color(0xFFF8F5FF);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NoirixApp());
}

class NoirixApp extends StatelessWidget {
  const NoirixApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: purple,
      brightness: Brightness.dark,
    ).copyWith(primary: purple, secondary: purpleLight, surface: panel);
    return MaterialApp(
      title: 'NOIRIX',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: bg,
        dividerColor: border,
      ),
      home: const SplashGate(),
    );
  }
}

class SplashGate extends StatefulWidget {
  const SplashGate({super.key});
  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    )..forward();
    Future<void>.delayed(const Duration(milliseconds: 1450), () {
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const AudienceGate()),
      );
    });
  }
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: Center(
      child: ScaleTransition(
        scale: CurvedAnimation(parent: controller, curve: Curves.easeOutBack),
        child: RichText(
          text: const TextSpan(
            style: TextStyle(
              color: white, fontSize: 42, fontWeight: FontWeight.w900,
              letterSpacing: 5,
            ),
            children: [
              TextSpan(text: 'NOIRIX'),
              TextSpan(text: '.', style: TextStyle(color: purple)),
            ],
          ),
        ),
      ),
    ),
  );
}


class AudienceGate extends StatefulWidget {
  const AudienceGate({super.key});

  @override
  State<AudienceGate> createState() => _AudienceGateState();
}

class _AudienceGateState extends State<AudienceGate> {
  final _dayController = TextEditingController();
  final _monthController = TextEditingController();
  final _yearController = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadSavedAudience();
  }

  @override
  void dispose() {
    _dayController.dispose();
    _monthController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedAudience() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('noirix_audience_group');
      AudienceAgeGroup? group;
      for (final candidate in AudienceAgeGroup.values) {
        if (candidate.name == saved) {
          group = candidate;
          break;
        }
      }

      if (group != null) {
        await _enterApp(group, saveChoice: false);
        return;
      }
    } catch (_) {
      // If local preferences cannot be read, ask for the age again.
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _enterApp(
    AudienceAgeGroup group, {
    bool saveChoice = true,
  }) async {
    if (mounted) {
      setState(() => _saving = true);
    }
    try {
      if (saveChoice) {
        final prefs = await SharedPreferences.getInstance();
        // Store only the broad age group. The entered date of birth is never saved.
        await prefs.setString('noirix_audience_group', group.name);
      }
      // Apply age and content-rating settings before the Mobile Ads SDK starts
      // or any rewarded/interstitial ad can be requested.
      await AdsService.instance.initializeForAudience(group);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      );
    } catch (_) {
      // A privacy/ad SDK setup issue must not block wallpaper browsing.
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      );
    }
  }

  Future<void> _continue() async {
    final day = int.tryParse(_dayController.text.trim());
    final month = int.tryParse(_monthController.text.trim());
    final year = int.tryParse(_yearController.text.trim());
    final now = DateTime.now();

    if (day == null ||
        month == null ||
        year == null ||
        year < 1900 ||
        year > now.year ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31) {
      _showDateError();
      return;
    }

    final dateOfBirth = DateTime(year, month, day);
    if (dateOfBirth.year != year ||
        dateOfBirth.month != month ||
        dateOfBirth.day != day ||
        dateOfBirth.isAfter(now)) {
      _showDateError();
      return;
    }

    await _enterApp(ageGroupForDateOfBirth(dateOfBirth));
  }

  void _showDateError() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Please enter a valid date of birth.'),
      backgroundColor: Color(0xFF3A1725),
    ));
  }

  Future<void> _skip() => _enterApp(AudienceAgeGroup.unknown);

  Widget _dateField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required int maxLength,
    required double width,
  }) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: maxLength,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(color: white, fontSize: 17),
        decoration: InputDecoration(
          counterText: '',
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: panel,
          labelStyle: const TextStyle(color: purpleLight),
          hintStyle: const TextStyle(color: Color(0xFF756B83)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: purple),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _saving) {
      return const Scaffold(
        backgroundColor: bg,
        body: Center(child: CircularProgressIndicator(color: purple)),
      );
    }

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'NOIRIX.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: white,
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 4,
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Enter your date of birth',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'This helps us choose age-appropriate ads. Your date of '
                    'birth is not saved. Only an age group is stored on this '
                    'device. You can also skip.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFAAA1B7),
                      fontSize: 13,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 26),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _dateField(
                        controller: _dayController,
                        label: 'Day',
                        hint: 'DD',
                        maxLength: 2,
                        width: 76,
                      ),
                      const SizedBox(width: 10),
                      _dateField(
                        controller: _monthController,
                        label: 'Month',
                        hint: 'MM',
                        maxLength: 2,
                        width: 84,
                      ),
                      const SizedBox(width: 10),
                      _dateField(
                        controller: _yearController,
                        label: 'Year',
                        hint: 'YYYY',
                        maxLength: 4,
                        width: 112,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _continue,
                    style: FilledButton.styleFrom(
                      backgroundColor: purple,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Continue'),
                  ),
                  TextButton(
                    onPressed: _skip,
                    child: const Text(
                      'Skip',
                      style: TextStyle(color: purpleLight),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const categories = [
    'All', 'Live', 'Dark', 'Aura', 'Nature', 'Cars', 'Anime',
    'Space', 'Abstract', 'Aesthetic', 'Animals',
  ];
  final service = WallpaperService();
  final searchController = TextEditingController();
  List<Wallpaper> wallpapers = [];
  Set<int> favorites = {};
  bool loading = true;
  String? error;
  String category = 'All';
  String query = '';
  int tab = 0;
  bool _privacyOptionsRequired = false;

  @override
  void initState() {
    super.initState();
    loadWallpapers();
    loadFavorites();
    _loadPrivacyOptionsRequirement();
  }
  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> loadWallpapers() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await service.fetchWallpapers();
      if (!mounted) {
        return;
      }
      setState(() { wallpapers = result; loading = false; });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() { error = e.toString(); loading = false; });
    }
  }

  Future<void> loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final values = prefs.getStringList('noirix_favorite_ids') ?? [];
    if (!mounted) {
      return;
    }
    setState(() {
      favorites = values.map(int.tryParse).whereType<int>().toSet();
    });
  }

  Future<void> toggleFavorite(int id) async {
    setState(() {
      if (!favorites.add(id)) {
        favorites.remove(id);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'noirix_favorite_ids',
      favorites.map((value) => value.toString()).toList(),
    );
  }

  List<Wallpaper> get visibleItems {
    Iterable<Wallpaper> items = wallpapers;
    if (category != 'All') {
      items = items.where((w) => w.category == category);
    }
    if (tab == 1) {
      items = items.where((w) => w.isTrending);
    }
    if (tab == 2) {
      items = items.where((w) => favorites.contains(w.id));
    }
    final term = query.trim().toLowerCase();
    if (term.isNotEmpty) {
      items = items.where((w) =>
        w.title.toLowerCase().contains(term) ||
        w.category.toLowerCase().contains(term));
    }
    return items.toList(growable: false);
  }

  void selectTab(int value) {
    setState(() {
      tab = value; category = 'All'; query = '';
      searchController.clear();
    });
  }

  void openWallpaper(Wallpaper wallpaper) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => WallpaperDetails(
          wallpaper: wallpaper,
          isFavorite: favorites.contains(wallpaper.id),
          onFavorite: () { toggleFavorite(wallpaper.id); },
        ),
      ),
    ).then((_) {
      AdsService.instance.onWallpaperPreviewClosed();
    });
  }
  @override
  Widget build(BuildContext context) {
    final isHome = tab == 0;
    final live = isHome && category == 'Live';
    final title = tab == 1 ? 'Trending Wallpapers' : 'Your Favorites';

    return Scaffold(
      body: SafeArea(
        child: tab == 3
            ? Column(children: [_topBar(), Expanded(child: settingsView())])
            : CustomScrollView(
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _FixedHeaderDelegate(height: 52, child: _topBar()),
                  ),
                  if (isHome)
                    const SliverToBoxAdapter(child: AnimatedWelcomeBanner()),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _FixedHeaderDelegate(
                      height: isHome ? 112 : 64,
                      child: _searchAndCategories(isHome),
                    ),
                  ),
                  if (!isHome)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 15, 18, 10),
                        child: Text(title, style: const TextStyle(
                          color: white, fontSize: 20, fontWeight: FontWeight.w800,
                        )),
                      ),
                    ),
                  if (live)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.auto_awesome,
                        title: 'Live Wallpapers',
                        message: 'Live wallpapers are coming soon to NOIRIX.',
                      ),
                    )
                  else
                    _gallerySliver(),
                ],
              ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: panel,
        indicatorColor: purple.withValues(alpha: 0.22),
        selectedIndex: tab,
        onDestinationSelected: selectTab,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.trending_up), label: 'Trending'),
          NavigationDestination(icon: Icon(Icons.favorite_border), label: 'Favorites'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
        ],
      ),
    );
  }

  Widget _topBar() => Container(
        color: bg,
        height: 52,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        alignment: Alignment.centerLeft,
        child: RichText(
          text: const TextSpan(
            style: TextStyle(
              color: white, fontSize: 23, fontWeight: FontWeight.w900,
              letterSpacing: 3,
            ),
            children: [
              TextSpan(text: 'NOIRIX'),
              TextSpan(text: '.', style: TextStyle(color: purple)),
            ],
          ),
        ),
      );

  Widget _searchAndCategories(bool showCategories) => Container(
        color: bg,
        height: showCategories ? 112 : 64,
        padding: EdgeInsets.only(top: showCategories ? 0 : 4, bottom: 4),
        child: Column(children: [
          SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: TextField(
                controller: searchController,
                onChanged: (v) => setState(() => query = v),
                decoration: InputDecoration(
                  hintText: 'Search wallpapers...',
                  hintStyle: const TextStyle(color: Color(0xFF756B83)),
                  prefixIcon: const Icon(Icons.search, color: purpleLight),
                  suffixIcon: query.isEmpty ? null : IconButton(
                    onPressed: () {
                      searchController.clear();
                      setState(() => query = '');
                    },
                    icon: const Icon(Icons.close, color: purpleLight),
                  ),
                  filled: true, fillColor: panel,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(color: border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(color: purple),
                  ),
                ),
              ),
            ),
          ),
          if (showCategories)
            SizedBox(
              height: 56,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final value = categories[index];
                  final selected = category == value;
                  return ChoiceChip(
                    label: Text(value),
                    selected: selected,
                    onSelected: (_) => setState(() => category = value),
                    showCheckmark: false,
                    selectedColor: purple,
                    backgroundColor: panel,
                    side: BorderSide(color: selected ? purple : border),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : const Color(0xFFA49AAF),
                      fontSize: 11, fontWeight: FontWeight.w600,
                    ),
                  );
                },
              ),
            ),
        ]),
      );

  Widget _gallerySliver() {
    if (loading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CircularProgressIndicator(color: purple)),
      );
    }
    if (error != null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyState(
          icon: Icons.wifi_off,
          title: 'Could not load wallpapers',
          message: 'Check your internet connection and try again.',
          action: 'Retry', onAction: loadWallpapers,
        ),
      );
    }
    final items = visibleItems;
    if (items.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyState(
          icon: Icons.search,
          title: tab == 2 ? 'No favorites yet' : 'No wallpapers found',
          message: tab == 2
              ? 'Save wallpapers you like and they will appear here.'
              : 'Try another category or search.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 22),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final wallpaper = items[index];
            return WallpaperCard(
              wallpaper: wallpaper,
              onTap: () => openWallpaper(wallpaper),
            );
          },
          childCount: items.length,
        ),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, crossAxisSpacing: 12,
          mainAxisSpacing: 14, childAspectRatio: 9 / 16,
        ),
      ),
    );
  }

  Future<void> _loadPrivacyOptionsRequirement() async {
    if (!mounted) return;
    setState(() {
      _privacyOptionsRequired =
          AdsService.instance.isPrivacyOptionsRequired;
    });
  }

  Future<void> _openPrivacyOptions() async {
    await AdsService.instance.showPrivacyOptionsForm();
    if (!mounted) return;
    setState(() {
      _privacyOptionsRequired =
          AdsService.instance.isPrivacyOptionsRequired;
    });
  }

  Widget settingsView() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const Text('SETTINGS', style: TextStyle(
        color: purpleLight, fontSize: 10, letterSpacing: 2,
        fontWeight: FontWeight.bold,
      )),
      const SizedBox(height: 10),
      const Text('About NOIRIX', style: TextStyle(
        color: white, fontSize: 25, fontWeight: FontWeight.w800,
      )),
      const SizedBox(height: 20),
      SettingsTile(icon: Icons.wallpaper, title: 'Wallpaper collection',
        subtitle: '${wallpapers.length} wallpapers available'),
      SettingsTile(icon: Icons.favorite, title: 'Your favorites',
        subtitle: '${favorites.length} saved wallpapers'),
      const SettingsTile(icon: Icons.info_outline, title: 'App version',
        subtitle: 'NOIRIX 1.0.0'),
      if (_privacyOptionsRequired) ...[
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: _openPrivacyOptions,
          icon: const Icon(Icons.privacy_tip_outlined),
          label: const Text('Privacy options'),
          style: TextButton.styleFrom(foregroundColor: purpleLight),
        ),
      ],
      const SizedBox(height: 20),
      const Text('WHERE DARKNESS MEETS DESIGN', textAlign: TextAlign.center,
        style: TextStyle(color: Color(0xFF756B83), fontSize: 9, letterSpacing: 2)),
    ],
  );
}

class WallpaperCard extends StatelessWidget {
  const WallpaperCard({
    required this.wallpaper,
    required this.onTap,
    super.key,
  });
  final Wallpaper wallpaper;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: panel,
    borderRadius: BorderRadius.circular(10),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AspectRatio(
            aspectRatio: 9 / 16,
            child: CachedNetworkImage(
              imageUrl: wallpaper.imageUrl, fit: BoxFit.contain,
              placeholder: (_, _) => Container(
                color: panel2,
                child: const Center(child: CircularProgressIndicator(
                  strokeWidth: 2, color: purple,
                )),
              ),
              errorWidget: (_, _, _) => const ColoredBox(
                color: panel2,
                child: Center(child: Icon(Icons.broken_image_outlined, color: purpleLight)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class WallpaperDetails extends StatefulWidget {
  const WallpaperDetails({
    required this.wallpaper, required this.isFavorite,
    required this.onFavorite, super.key,
  });
  final Wallpaper wallpaper;
  final bool isFavorite;
  final VoidCallback onFavorite;
  @override
  State<WallpaperDetails> createState() => _WallpaperDetailsState();
}

class _WallpaperDetailsState extends State<WallpaperDetails> {
  late bool favorite;
  bool downloading = false;
  bool sharing = false;
  OverlayEntry? _downloadToastEntry;
  Timer? _downloadToastTimer;

  @override
  void initState() {
    super.initState();
    favorite = widget.isFavorite;
  }

  @override
  void dispose() {
    _downloadToastTimer?.cancel();
    _downloadToastEntry?.remove();
    super.dispose();
  }

  void _showDownloadSuccessToast() {
    _downloadToastTimer?.cancel();
    _downloadToastEntry?.remove();

    final overlay = Overlay.of(context);
    _downloadToastEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.paddingOf(context).top + 12,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF241536),
                  borderRadius: BorderRadius.circular(40),
                  border: Border.all(color: border, width: 0.7),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_rounded,
                      color: Color(0xFF22C55E),
                      size: 19,
                    ),
                    SizedBox(width: 7),
                    Text(
                      'Downloaded',
                      style: TextStyle(
                        color: white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_downloadToastEntry!);
    _downloadToastTimer = Timer(const Duration(seconds: 2), () {
      _downloadToastEntry?.remove();
      _downloadToastEntry = null;
    });
  }

  Future<void> download() async {
    if (downloading) {
      return;
    }
    setState(() => downloading = true);
    try {
      final rewardResult = await AdsService.instance.showRewardedAd();
      if (!mounted) {
        return;
      }
      if (rewardResult == RewardedAdResult.unavailable) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Ad not available. Please try again.'),
          backgroundColor: Color(0xFF3A1725),
        ));
        return;
      }
      if (rewardResult != RewardedAdResult.earned) {
        return;
      }

      final response = await http.get(Uri.parse(widget.wallpaper.imageUrl))
          .timeout(const Duration(seconds: 35));
      if (response.statusCode != 200) {
        throw Exception('Image download failed.');
      }
      final name = widget.wallpaper.title
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '-');
      await Gal.putImageBytes(
        response.bodyBytes,
        name: 'NOIRIX-$name',
        album: 'NOIRIX',
      );
      if (!mounted) {
        return;
      }
      _showDownloadSuccessToast();
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Download failed: $e'),
        backgroundColor: const Color(0xFF3A1725),
      ));
    } finally {
      if (mounted) {
        setState(() => downloading = false);
      }
    }
  }

  Future<void> shareWallpaper() async {
    if (sharing) {
      return;
    }
    setState(() => sharing = true);
    try {
      final response = await http.get(Uri.parse(widget.wallpaper.imageUrl))
          .timeout(const Duration(seconds: 35));
      if (response.statusCode != 200) {
        throw Exception('Image could not be loaded.');
      }
      final imagePath = Uri.parse(widget.wallpaper.imageUrl).path.toLowerCase();
      final extension = imagePath.endsWith('.png')
          ? 'png'
          : imagePath.endsWith('.webp')
              ? 'webp'
              : imagePath.endsWith('.gif')
                  ? 'gif'
                  : 'jpg';
      final mimeType = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };
      final name = widget.wallpaper.title
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '-');
      await Share.shareXFiles(
        [
          XFile.fromData(
            response.bodyBytes,
            mimeType: mimeType,
            name: 'NOIRIX-$name.$extension',
          ),
        ],
        text: widget.wallpaper.title,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not share this wallpaper. Please try again.'),
        backgroundColor: Color(0xFF3A1725),
      ));
    } finally {
      if (mounted) {
        setState(() => sharing = false);
      }
    }
  }

  bool showingInfo = false;

  Widget _controlSurface({required Widget child, required VoidCallback onTap, double size = 48}) {
    return Material(
      color: Colors.black.withValues(alpha: 0.58),
      shape: const CircleBorder(side: BorderSide(color: border, width: 1)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: size, height: size, child: Center(child: child)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: 9 / 16,
            child: CachedNetworkImage(
              imageUrl: widget.wallpaper.imageUrl,
              fit: BoxFit.cover,
              placeholder: (_, _) => const Center(
                child: CircularProgressIndicator(color: purple),
              ),
              errorWidget: (_, _, _) => const Center(
                child: Icon(Icons.broken_image_outlined, color: purpleLight, size: 36),
              ),
            ),
          ),
        ),
        if (showingInfo)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => showingInfo = false),
              child: ColoredBox(color: Colors.black.withValues(alpha: 0.28)),
            ),
          ),
        if (showingInfo)
          Positioned(
            left: 16,
            right: 16,
            bottom: 100 + MediaQuery.paddingOf(context).bottom,
            child: GestureDetector(
              onTap: () {},
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: panel.withValues(alpha: 0.97),
                  border: Border.all(color: border),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.wallpaper.title,
                      style: const TextStyle(
                        color: white, fontSize: 19, fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.wallpaper.category.toUpperCase(),
                      style: const TextStyle(
                        color: purpleLight, fontSize: 10,
                        fontWeight: FontWeight.bold, letterSpacing: 1.5,
                      ),
                    ),
                    if (widget.wallpaper.description.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(
                        widget.wallpaper.description,
                        style: const TextStyle(
                          color: Color(0xFFB0A7BC), fontSize: 12, height: 1.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          top: 8,
          left: 12,
          child: SafeArea(
            child: _controlSurface(
              onTap: () => Navigator.of(context).pop(),
              child: const Icon(Icons.close_rounded, color: white, size: 25),
            ),
          ),
        ),
        Positioned(
          top: 8,
          right: 12,
          child: SafeArea(
            child: _controlSurface(
              onTap: () {
                setState(() => favorite = !favorite);
                widget.onFavorite();
              },
              child: Icon(
                favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: favorite ? const Color(0xFFFF5B9D) : white,
                size: 24,
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 16 + MediaQuery.paddingOf(context).bottom,
          left: 0,
          right: 0,
          child: Center(
            child: _controlSurface(
              size: 58,
              onTap: downloading ? () {} : download,
              child: downloading
                  ? const SizedBox(
                      width: 22, height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: white),
                    )
                  : const Icon(Icons.arrow_downward_rounded, color: white, size: 29),
            ),
          ),
        ),
        Positioned(
          left: 12,
          bottom: 21 + MediaQuery.paddingOf(context).bottom,
          child: _controlSurface(
            onTap: () => setState(() => showingInfo = !showingInfo),
            child: const Text(
              'i',
              style: TextStyle(
                color: white, fontSize: 29, height: 1,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        Positioned(
          right: 12,
          bottom: 21 + MediaQuery.paddingOf(context).bottom,
          child: _controlSurface(
            onTap: sharing ? () {} : shareWallpaper,
            child: sharing
                ? const SizedBox(
                    width: 21, height: 21,
                    child: CircularProgressIndicator(
                      strokeWidth: 2, color: white,
                    ),
                  )
                : const CustomPaint(
                    size: Size(25, 25),
                    painter: _CurvedShareArrowPainter(),
                  ),
          ),
        ),
      ],
    ),
  );
}

class _CurvedShareArrowPainter extends CustomPainter {
  const _CurvedShareArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final curve = Path()
      ..moveTo(4.5, size.height - 4)
      ..cubicTo(4.5, size.height * 0.48, size.width * 0.42,
          size.height * 0.27, size.width - 4, size.height * 0.27);
    canvas.drawPath(curve, paint);

    final arrowHead = Path()
      ..moveTo(size.width * 0.56, 2.5)
      ..lineTo(size.width - 3, size.height * 0.27)
      ..lineTo(size.width * 0.56, size.height * 0.53);
    canvas.drawPath(arrowHead, paint);
  }

  @override
  bool shouldRepaint(covariant _CurvedShareArrowPainter oldDelegate) => false;
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon, required this.title, required this.message,
    this.action, this.onAction, super.key,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: purple, size: 42),
        const SizedBox(height: 14),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(
          color: white, fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: const TextStyle(
          color: Color(0xFF91889E), fontSize: 12, height: 1.5)),
        if (action != null && onAction != null) ...[
          const SizedBox(height: 18),
          FilledButton(onPressed: onAction, child: Text(action!)),
        ],
      ]),
    ),
  );
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    required this.icon, required this.title, required this.subtitle, super.key,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: panel, border: Border.all(color: border),
      borderRadius: BorderRadius.circular(10)),
    child: Row(children: [
      Icon(icon, color: purpleLight),
      const SizedBox(width: 13),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: white, fontWeight: FontWeight.w700)),
        const SizedBox(height: 3),
        Text(subtitle, style: const TextStyle(color: Color(0xFF91889E), fontSize: 11)),
      ])),
    ]),
  );
}

// CI trigger: first Flutter build validation.

class _FixedHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _FixedHeaderDelegate({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      child;

  @override
  bool shouldRebuild(covariant _FixedHeaderDelegate oldDelegate) =>
      height != oldDelegate.height || child != oldDelegate.child;
}

class AnimatedWelcomeBanner extends StatefulWidget {
  const AnimatedWelcomeBanner({super.key});

  @override
  State<AnimatedWelcomeBanner> createState() => _AnimatedWelcomeBannerState();
}

class _AnimatedWelcomeBannerState extends State<AnimatedWelcomeBanner> {
  Timer? _timer;
  bool _showSecondMessage = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) setState(() => _showSecondMessage = !_showSecondMessage);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        height: 112,
        width: double.infinity,
        color: bg,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
        child: ClipRect(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 700),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final isLeaving = animation.status == AnimationStatus.reverse;
              final offset = isLeaving
                  ? Tween<Offset>(begin: const Offset(-0.35, 0), end: Offset.zero)
                  : Tween<Offset>(begin: const Offset(0.35, 0), end: Offset.zero);
              return SlideTransition(
                position: animation.drive(offset),
                child: FadeTransition(opacity: animation, child: child),
              );
            },
            child: Text(
              _showSecondMessage
                  ? 'Your Wallpaper, Your Universe'
                  : 'Welcome to NOIRIX',
              key: ValueKey<bool>(_showSecondMessage),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: white, fontSize: 23, height: 1.12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      );
}

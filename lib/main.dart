import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String apiBaseUrl = 'https://daily-bibleverse-api.onrender.com/';
const String backgroundAssetPrefix = 'assets/backgrounds/';
const MethodChannel downloadsChannel = MethodChannel(
  'prabhatha_vachanam/downloads',
);

void main() {
  runApp(const PrabhathaVachanamApp());
}

class PrabhathaVachanamApp extends StatefulWidget {
  const PrabhathaVachanamApp({super.key});

  @override
  State<PrabhathaVachanamApp> createState() => _PrabhathaVachanamAppState();
}

class _PrabhathaVachanamAppState extends State<PrabhathaVachanamApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _setThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Prabhatha Vachanam',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB96D36),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFFFF9F0),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE6A15C),
          brightness: Brightness.dark,
        ),
      ),
      home: HomePage(themeMode: _themeMode, onThemeModeChanged: _setThemeMode),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final VerseApi _api = VerseApi();
  final FavoriteVerseStore _favoriteStore = FavoriteVerseStore();
  final Random _random = Random();
  final GlobalKey _dailyCardKey = GlobalKey();
  final GlobalKey _randomCardKey = GlobalKey();

  Verse? _dailyVerse;
  Verse? _randomVerse;
  String? _dailyBackground;
  String? _randomBackground;
  List<FavoriteVerse> _favorites = const [];
  List<String> _backgrounds = const [];
  bool _isDailyLoading = true;
  bool _isRandomLoading = false;
  bool _isSavingImage = false;
  String? _dailyError;
  String? _randomError;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    _loadDailyVerse();
    _loadRandomVerse();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadBackgrounds();
  }

  Future<void> _loadBackgrounds() async {
    final manifest = await AssetManifest.loadFromAssetBundle(
      DefaultAssetBundle.of(context),
    );
    final assets =
        manifest
            .listAssets()
            .where((asset) => asset.startsWith(backgroundAssetPrefix))
            .where(_isImageAsset)
            .toList()
          ..sort();

    if (!mounted) {
      return;
    }

    setState(() {
      _backgrounds = assets;
      _dailyBackground ??= _pickBackground();
      _randomBackground ??= _pickBackground();
    });
  }

  bool _isImageAsset(String asset) {
    final lower = asset.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp');
  }

  String? _pickBackground() {
    if (_backgrounds.isEmpty) {
      return null;
    }

    return _backgrounds[_random.nextInt(_backgrounds.length)];
  }

  Future<void> _loadDailyVerse() async {
    setState(() {
      _isDailyLoading = true;
      _dailyError = null;
    });

    try {
      final verse = await _api.fetchDailyVerse();

      if (!mounted) {
        return;
      }

      setState(() {
        _dailyVerse = verse;
        _dailyBackground = _pickBackground();
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _dailyError = 'Could not load today\'s verse.';
      });
    } finally {
      if (mounted) {
        setState(() => _isDailyLoading = false);
      }
    }
  }

  Future<void> _loadFavorites() async {
    final favorites = await _favoriteStore.load();

    if (!mounted) {
      return;
    }

    setState(() => _favorites = favorites);
  }

  Future<void> _loadRandomVerse() async {
    setState(() {
      _isRandomLoading = true;
      _randomError = null;
    });

    try {
      final verse = await _api.fetchRandomVerse();

      if (!mounted) {
        return;
      }

      setState(() {
        _randomVerse = verse;
        _randomBackground = _pickBackground();
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _randomError = 'Could not load a random verse.';
      });
    } finally {
      if (mounted) {
        setState(() => _isRandomLoading = false);
      }
    }
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
        ),
      ),
    );
  }

  void _openFavorites() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FavoritesPage(favorites: _favorites),
      ),
    );
  }

  bool _isFavorite(Verse? verse) {
    if (verse == null) {
      return false;
    }

    return _favorites.any(
      (favorite) => favorite.id == FavoriteVerse.idFor(verse),
    );
  }

  Future<void> _toggleFavorite(Verse? verse, String? backgroundAsset) async {
    if (verse == null) {
      return;
    }

    final favorite = FavoriteVerse.fromVerse(
      verse,
      backgroundAsset: backgroundAsset,
    );
    final exists = _favorites.any((item) => item.id == favorite.id);
    final updated = exists
        ? _favorites.where((item) => item.id != favorite.id).toList()
        : [favorite, ..._favorites];

    await _favoriteStore.save(updated);

    if (!mounted) {
      return;
    }

    setState(() => _favorites = updated);
    _showMessage(
      exists ? 'Removed from loved verses.' : 'Saved to loved verses.',
    );
  }

  Future<void> _shareVerseImage(GlobalKey key, Verse? verse) async {
    if (verse == null) {
      return;
    }

    try {
      final imageBytes = await _captureVerseImage(key);
      final file = await _writeVerseImageFile(imageBytes, verse);

      await Share.shareXFiles([
        XFile(file.path, mimeType: 'image/png'),
      ], text: '${verse.verse}\n${verse.reference}');
    } catch (_) {
      _showMessage('Could not share this verse image.');
    }
  }

  Future<void> _saveVerseImage(GlobalKey key, Verse? verse) async {
    if (verse == null || _isSavingImage) {
      return;
    }

    setState(() => _isSavingImage = true);

    try {
      final imageBytes = await _captureVerseImage(key);
      final savedPath = Platform.isAndroid
          ? await _saveVerseImageToDownloads(imageBytes)
          : (await _writeVerseImageFile(imageBytes, verse)).path;

      if (!mounted) {
        return;
      }

      _showMessage('Saved image to $savedPath');
    } on PlatformException catch (error) {
      if (error.code == 'storage_permission_denied') {
        _showMessage('Storage permission is needed to save this image.');
      } else {
        _showMessage('Could not save this verse image.');
      }
    } catch (_) {
      _showMessage('Could not save this verse image.');
    } finally {
      if (mounted) {
        setState(() => _isSavingImage = false);
      }
    }
  }

  Future<String> _saveVerseImageToDownloads(Uint8List imageBytes) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final savedPath = await downloadsChannel.invokeMethod<String>(
      'saveImage',
      {'fileName': 'vachanam_$timestamp.png', 'bytes': imageBytes},
    );

    if (savedPath == null || savedPath.isEmpty) {
      throw StateError('Android did not return a saved image path.');
    }

    return savedPath;
  }

  Future<Uint8List> _captureVerseImage(GlobalKey key) async {
    final context = key.currentContext;
    if (context == null) {
      throw StateError('Verse card is not ready yet.');
    }

    final boundary = context.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('Verse card cannot be captured.');
    }

    final pixelRatio = MediaQuery.devicePixelRatioOf(context).clamp(2.0, 3.0);

    await WidgetsBinding.instance.endOfFrame;

    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

    if (byteData == null) {
      throw StateError('Could not create image bytes.');
    }

    return byteData.buffer.asUint8List();
  }

  Future<File> _writeVerseImageFile(Uint8List imageBytes, Verse verse) async {
    final directory = await getApplicationDocumentsDirectory();
    final verseImagesDirectory = Directory('${directory.path}/verse_images');

    if (!await verseImagesDirectory.exists()) {
      await verseImagesDirectory.create(recursive: true);
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${verseImagesDirectory.path}/verse_$timestamp.png');
    return file.writeAsBytes(imageBytes, flush: true);
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prabhatha Vachanam'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Loved verses',
            onPressed: _openFavorites,
            icon: Badge.count(
              count: _favorites.length,
              isLabelVisible: _favorites.isNotEmpty,
              child: const Icon(Icons.favorite_outline, size: 22),
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined, size: 22),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadDailyVerse,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              Text(
                'Daily Verse',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              VerseCardWithActions(
                repaintKey: _dailyCardKey,
                title: 'Today\'s Verse',
                verse: _dailyVerse,
                backgroundAsset: _dailyBackground,
                isLoading: _isDailyLoading,
                errorMessage: _dailyError,
                isFavorite: _isFavorite(_dailyVerse),
                isSaving: _isSavingImage,
                onRetry: _loadDailyVerse,
                onFavorite: () =>
                    _toggleFavorite(_dailyVerse, _dailyBackground),
                onShare: () => _shareVerseImage(_dailyCardKey, _dailyVerse),
                onSave: () => _saveVerseImage(_dailyCardKey, _dailyVerse),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Random Verse',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton.filled(
                    tooltip: 'Open random verse',
                    onPressed: _isRandomLoading ? null : _loadRandomVerse,
                    icon: _isRandomLoading
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.onSecondaryContainer,
                            ),
                          )
                        : SvgPicture.asset(
                            'assets/icons/bible-icon.svg',
                            width: 24,
                            height: 24,
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              VerseCardWithActions(
                repaintKey: _randomCardKey,
                title: 'A Word For You',
                verse: _randomVerse,
                backgroundAsset: _randomBackground,
                isLoading: _isRandomLoading,
                errorMessage: _randomError,
                emptyMessage: 'Tap the cube to receive a random verse.',
                compactWhenEmpty: true,
                isFavorite: _isFavorite(_randomVerse),
                isSaving: _isSavingImage,
                onRetry: _loadRandomVerse,
                onFavorite: () =>
                    _toggleFavorite(_randomVerse, _randomBackground),
                onShare: () => _shareVerseImage(_randomCardKey, _randomVerse),
                onSave: () => _saveVerseImage(_randomCardKey, _randomVerse),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Appearance',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_outlined),
                label: Text('Light'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_outlined),
                label: Text('Dark'),
              ),
            ],
            selected: {
              themeMode == ThemeMode.dark ? ThemeMode.dark : ThemeMode.light,
            },
            onSelectionChanged: (selection) {
              onThemeModeChanged(selection.first);
            },
          ),
        ],
      ),
    );
  }
}

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key, required this.favorites});

  final List<FavoriteVerse> favorites;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Loved Verses')),
      body: favorites.isEmpty
          ? const Center(
              child: Text(
                'Loved verses will appear here.',
                textAlign: TextAlign.center,
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemBuilder: (context, index) {
                final favorite = favorites[index];

                return ListTile(
                  leading: const Icon(Icons.favorite),
                  title: Text(
                    favorite.reference,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    favorite.verse,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            FavoriteVerseImagePage(favorite: favorite),
                      ),
                    );
                  },
                );
              },
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemCount: favorites.length,
            ),
    );
  }
}

class FavoriteVerseImagePage extends StatelessWidget {
  const FavoriteVerseImagePage({super.key, required this.favorite});

  final FavoriteVerse favorite;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(favorite.reference)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            VerseCard(
              title: 'Loved Verse',
              verse: favorite.toVerse(),
              backgroundAsset: favorite.backgroundAsset,
            ),
          ],
        ),
      ),
    );
  }
}

class VerseCardWithActions extends StatelessWidget {
  const VerseCardWithActions({
    super.key,
    required this.repaintKey,
    required this.title,
    required this.verse,
    required this.backgroundAsset,
    required this.isFavorite,
    required this.onFavorite,
    required this.onShare,
    required this.onSave,
    this.isLoading = false,
    this.isSaving = false,
    this.errorMessage,
    this.emptyMessage = 'Verse will appear here.',
    this.compactWhenEmpty = false,
    this.onRetry,
  });

  final GlobalKey repaintKey;
  final String title;
  final Verse? verse;
  final String? backgroundAsset;
  final bool isFavorite;
  final bool isLoading;
  final bool isSaving;
  final String? errorMessage;
  final String emptyMessage;
  final bool compactWhenEmpty;
  final VoidCallback? onRetry;
  final VoidCallback onFavorite;
  final VoidCallback onShare;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final canUseVerse = verse != null && !isLoading && errorMessage == null;

    return Column(
      children: [
        RepaintBoundary(
          key: repaintKey,
          child: VerseCard(
            title: title,
            verse: verse,
            backgroundAsset: backgroundAsset,
            isLoading: isLoading,
            errorMessage: errorMessage,
            emptyMessage: emptyMessage,
            compactWhenEmpty: compactWhenEmpty,
            onRetry: onRetry,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            IconButton.filledTonal(
              tooltip: isFavorite ? 'Remove from loved verses' : 'Love verse',
              onPressed: canUseVerse ? onFavorite : null,
              icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Share verse image',
              onPressed: canUseVerse ? onShare : null,
              icon: const Icon(Icons.share_outlined),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Save verse image',
              onPressed: canUseVerse && !isSaving ? onSave : null,
              icon: isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_outlined),
            ),
          ],
        ),
      ],
    );
  }
}

class VerseCard extends StatelessWidget {
  const VerseCard({
    super.key,
    required this.title,
    required this.verse,
    required this.backgroundAsset,
    this.isLoading = false,
    this.errorMessage,
    this.emptyMessage = 'Verse will appear here.',
    this.compactWhenEmpty = false,
    this.onRetry,
  });

  final String title;
  final Verse? verse;
  final String? backgroundAsset;
  final bool isLoading;
  final String? errorMessage;
  final String emptyMessage;
  final bool compactWhenEmpty;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final hasVerse = verse != null;
    final height =
        compactWhenEmpty && !hasVerse && !isLoading && errorMessage == null
        ? 220.0
        : 430.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 26,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _VerseBackground(assetPath: backgroundAsset),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.26),
                  Colors.black.withValues(alpha: 0.48),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: Center(
                    child: _VerseContent(
                      verse: verse,
                      isLoading: isLoading,
                      errorMessage: errorMessage,
                      emptyMessage: emptyMessage,
                      onRetry: onRetry,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VerseContent extends StatelessWidget {
  const _VerseContent({
    required this.verse,
    required this.isLoading,
    required this.errorMessage,
    required this.emptyMessage,
    this.onRetry,
  });

  final Verse? verse;
  final bool isLoading;
  final String? errorMessage;
  final String emptyMessage;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const CircularProgressIndicator(color: Colors.white);
    }

    if (errorMessage != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white70),
              ),
              child: const Text('Try again'),
            ),
          ],
        ],
      );
    }

    if (verse == null) {
      return Text(
        emptyMessage,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Text(
                  verse!.verse,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    height: 1.22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          verse!.reference,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.86),
            fontSize: 15,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _VerseBackground extends StatelessWidget {
  const _VerseBackground({required this.assetPath});

  final String? assetPath;

  @override
  Widget build(BuildContext context) {
    if (assetPath != null) {
      return Image.asset(
        assetPath!,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            const _FallbackBackground(),
      );
    }

    return const _FallbackBackground();
  }
}

class _FallbackBackground extends StatelessWidget {
  const _FallbackBackground();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF70B7D8),
            Color(0xFFF3D36B),
            Color(0xFFE08161),
            Color(0xFF7B466C),
          ],
        ),
      ),
    );
  }
}

class Verse {
  const Verse({required this.verse, required this.reference, this.date});

  final String verse;
  final String reference;
  final String? date;

  factory Verse.fromJson(Map<String, dynamic> json) {
    final verse = json['verse'] as String? ?? '';
    final reference = json['reference'] as String? ?? '';

    if (verse.trim().isEmpty || reference.trim().isEmpty) {
      throw const FormatException('Verse response is missing required fields.');
    }

    return Verse(
      date: json['date'] as String?,
      verse: verse,
      reference: reference,
    );
  }
}

class FavoriteVerse {
  const FavoriteVerse({
    required this.id,
    required this.verse,
    required this.reference,
    this.date,
    this.backgroundAsset,
  });

  final String id;
  final String verse;
  final String reference;
  final String? date;
  final String? backgroundAsset;

  static String idFor(Verse verse) {
    return '${verse.reference.trim()}|${verse.verse.trim()}';
  }

  factory FavoriteVerse.fromVerse(Verse verse, {String? backgroundAsset}) {
    return FavoriteVerse(
      id: idFor(verse),
      verse: verse.verse,
      reference: verse.reference,
      date: verse.date,
      backgroundAsset: backgroundAsset,
    );
  }

  factory FavoriteVerse.fromJson(Map<String, dynamic> json) {
    return FavoriteVerse(
      id: json['id'] as String? ?? '',
      verse: json['verse'] as String? ?? '',
      reference: json['reference'] as String? ?? '',
      date: json['date'] as String?,
      backgroundAsset: json['backgroundAsset'] as String?,
    );
  }

  Verse toVerse() {
    return Verse(verse: verse, reference: reference, date: date);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'verse': verse,
      'reference': reference,
      'date': date,
      'backgroundAsset': backgroundAsset,
    };
  }
}

class FavoriteVerseStore {
  static const String _storageKey = 'favorite_verses';

  Future<List<FavoriteVerse>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final values = preferences.getStringList(_storageKey) ?? const [];

    return values
        .map((value) => jsonDecode(value) as Map<String, dynamic>)
        .map(FavoriteVerse.fromJson)
        .where((favorite) => favorite.id.isNotEmpty)
        .toList();
  }

  Future<void> save(List<FavoriteVerse> favorites) async {
    final preferences = await SharedPreferences.getInstance();
    final values = favorites
        .map((favorite) => jsonEncode(favorite.toJson()))
        .toList();

    await preferences.setStringList(_storageKey, values);
  }
}

class VerseApi {
  VerseApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<Verse> fetchDailyVerse() {
    return _fetch(Uri.parse('${apiBaseUrl}daily'));
  }

  Future<Verse> fetchRandomVerse() {
    return _fetch(Uri.parse(apiBaseUrl));
  }

  Future<Verse> _fetch(Uri uri) async {
    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Request failed with status ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Verse response must be a JSON object.');
    }

    return Verse.fromJson(decoded);
  }
}

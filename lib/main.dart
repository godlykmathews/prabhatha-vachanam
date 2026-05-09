import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

const String apiBaseUrl = 'https://daily-bibleverse-api.onrender.com/';
const String backgroundAssetPrefix = 'assets/backgrounds/';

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
  final Random _random = Random();

  Verse? _dailyVerse;
  Verse? _randomVerse;
  String? _dailyBackground;
  String? _randomBackground;
  List<String> _backgrounds = const [];
  bool _isDailyLoading = true;
  bool _isRandomLoading = false;
  String? _dailyError;
  String? _randomError;

  @override
  void initState() {
    super.initState();
    _loadDailyVerse();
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prabhatha Vachanam'),
        centerTitle: false,
        actions: [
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
              VerseCard(
                title: 'Today\'s Verse',
                verse: _dailyVerse,
                backgroundAsset: _dailyBackground,
                isLoading: _isDailyLoading,
                errorMessage: _dailyError,
                onRetry: _loadDailyVerse,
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
                  FilledButton.tonalIcon(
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
                        : const Icon(Icons.door_front_door_outlined),
                    label: const Text('Open'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              VerseCard(
                title: 'A Word For You',
                verse: _randomVerse,
                backgroundAsset: _randomBackground,
                isLoading: _isRandomLoading,
                errorMessage: _randomError,
                emptyMessage: 'Tap the cube to receive a random verse.',
                compactWhenEmpty: true,
                onRetry: _loadRandomVerse,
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
    return Verse(
      date: json['date'] as String?,
      verse: json['verse'] as String? ?? '',
      reference: json['reference'] as String? ?? '',
    );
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
    final response = await _client.get(uri);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Request failed with status ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return Verse.fromJson(decoded);
  }
}

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

void main() => runApp(const MusicApp());

class Song {
  final String title;
  final String artist;
  final Color color;
  final int durationSec;
  final String? artworkUrl;
  final bool isAlbum;
  final List<double> waveBars;

  const Song({
    required this.title,
    required this.artist,
    required this.color,
    this.durationSec = 210,
    this.artworkUrl,
    this.isAlbum = false,
    this.waveBars = const [],
  });

  static List<double> generateWave(String seedStr, {int count = 48}) {
    var hash = 17;
    for (final code in seedStr.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    final rnd = Random(hash);
    return List.generate(count, (_) => 0.18 + rnd.nextDouble() * 0.82);
  }

  List<double> effectiveWave() {
    if (waveBars.isNotEmpty) return waveBars;
    return generateWave('$title-$artist');
  }

  Song copyWith({
    String? title,
    String? artist,
    Color? color,
    int? durationSec,
    String? artworkUrl,
    bool? isAlbum,
    List<double>? waveBars,
  }) {
    return Song(
      title: title ?? this.title,
      artist: artist ?? this.artist,
      color: color ?? this.color,
      durationSec: durationSec ?? this.durationSec,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      isAlbum: isAlbum ?? this.isAlbum,
      waveBars: waveBars ?? this.waveBars,
    );
  }
}

final List<Song> initialSongs = [
  Song(
    title: 'Kill The King',
    artist: 'Megadeth',
    color: const Color(0xFFB3261E),
    durationSec: 222,
    waveBars: Song.generateWave('Kill The King Megadeth'),
  ),
  Song(
    title: 'Master of Puppets',
    artist: 'Metallica',
    color: const Color(0xFF546E7A),
    durationSec: 515,
    waveBars: Song.generateWave('Master of Puppets Metallica'),
  ),
  Song(
    title: 'Bohemian Rhapsody',
    artist: 'Queen',
    color: const Color(0xFF6A1B9A),
    durationSec: 354,
    waveBars: Song.generateWave('Bohemian Rhapsody Queen'),
  ),
  Song(
    title: 'Back in Black',
    artist: 'AC/DC',
    color: const Color(0xFF212121),
    durationSec: 255,
    waveBars: Song.generateWave('Back in Black AC/DC'),
  ),
  Song(
    title: 'Paranoid',
    artist: 'Black Sabbath',
    color: const Color(0xFF00695C),
    durationSec: 168,
    waveBars: Song.generateWave('Paranoid Black Sabbath'),
  ),
  Song(
    title: 'Holy Wars... The Punishment Due',
    artist: 'Megadeth',
    color: const Color(0xFFE65100),
    durationSec: 396,
    waveBars: Song.generateWave('Holy Wars Megadeth'),
  ),
  Song(
    title: 'One',
    artist: 'Metallica',
    color: const Color(0xFF37474F),
    durationSec: 446,
    waveBars: Song.generateWave('One Metallica'),
  ),
  Song(
    title: 'Highway to Hell',
    artist: 'AC/DC',
    color: const Color(0xFFC62828),
    durationSec: 208,
    waveBars: Song.generateWave('Highway to Hell AC/DC'),
  ),
  Song(
    title: 'Smoke on the Water',
    artist: 'Deep Purple',
    color: const Color(0xFF283593),
    durationSec: 340,
    waveBars: Song.generateWave('Smoke on the Water Deep Purple'),
  ),
  Song(
    title: 'Crazy Train',
    artist: 'Ozzy Osbourne',
    color: const Color(0xFF2E7D32),
    durationSec: 296,
    waveBars: Song.generateWave('Crazy Train Ozzy Osbourne'),
  ),
  Song(
    title: 'Symphony of Destruction',
    artist: 'Megadeth',
    color: const Color(0xFF4E342E),
    durationSec: 242,
    waveBars: Song.generateWave('Symphony of Destruction Megadeth'),
  ),
  Song(
    title: 'Enter Sandman',
    artist: 'Metallica',
    color: const Color(0xFF1565C0),
    durationSec: 331,
    waveBars: Song.generateWave('Enter Sandman Metallica'),
  ),
];

class CatalogService {
  static final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 6);

  static Future<String?> lookupArtwork(String title, String artist) async {
    final query = Uri.encodeQueryComponent('$title$artist');
    final uri = Uri.parse(
      'https://itunes.apple.com/search?term=$query&media=music&entity=song&limit=1',
    );
    try {
      final req = await _client.getUrl(uri);
      final resp = await req.close().timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      final body = await resp.transform(utf8.decoder).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final results = (decoded['results'] as List?) ?? const [];
      if (results.isEmpty) return null;
      final first = results.first as Map<String, dynamic>;
      final rawUrl = first['artworkUrl100'] as String?;
      if (rawUrl == null || rawUrl.isEmpty) return null;
      return rawUrl.replaceAll('100x100bb', '600x600bb');
    } catch (_) {
      return null;
    }
  }

  static Future<List<Song>> searchSongs(String term) async {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return const [];
    final uri = Uri.parse(
      'https://itunes.apple.com/search?term=${Uri.encodeQueryComponent(trimmed)}&media=music&entity=song&limit=18',
    );
    try {
      final req = await _client.getUrl(uri);
      final resp = await req.close().timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return const [];
      final body = await resp.transform(utf8.decoder).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final results = (decoded['results'] as List?) ?? const [];
      final out = <Song>[];
      for (final item in results) {
        if (item is! Map<String, dynamic>) continue;
        final title = (item['trackName'] as String?)?.trim();
        final artist = (item['artistName'] as String?)?.trim();
        if (title == null || title.isEmpty || artist == null || artist.isEmpty) {
          continue;
        }
        final millis = (item['trackTimeMillis'] as num?)?.toInt() ?? 210000;
        final sec = max(30, (millis / 1000).round());
        final art100 = item['artworkUrl100'] as String?;
        final artHi = art100?.replaceAll('100x100bb', '600x600bb');
        var hash = 7;
        for (final c in '$title\vert{}$artist'.codeUnits) {
          hash = (hash * 31 + c) & 0x7fffffff;
        }
        final hue = (hash % 360).toDouble();
        final color = HSVColor.fromAHSV(1, hue, 0.58, 0.52).toColor();
        out.add(
          Song(
            title: title,
            artist: artist,
            color: color,
            durationSec: sec,
            artworkUrl: artHi,
            waveBars: Song.generateWave('$title-$artist'),
          ),
        );
      }
      return out;
    } catch (_) {
      return const [];
    }
  }
}
int _lev(String a, String b) {
  final dp = List.generate(a.length + 1, (i) => List<int>.filled(b.length + 1, 0));
  for (var i = 0; i <= a.length; i++) {
    dp[i][0] = i;
  }
  for (var j = 0; j <= b.length; j++) {
    dp[0][j] = j;
  }
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      dp[i][j] = min(min(dp[i - 1][j] + 1, dp[i][j - 1] + 1), dp[i - 1][j - 1] + cost);
    }
  }
  return dp[a.length][b.length];
}

bool fuzzyMatch(String query, Song s) {
  final words = '${s.title} ${s.artist}'.toLowerCase().split(RegExp(r'\s+'));
  final tokens = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return false;
  for (final t in tokens) {
    var ok = false;
    for (final w in words) {
      final p = w.length >= t.length ? w.substring(0, t.length) : w;
      final allowed = t.length > 3 ? 1 : 0;
      if (_lev(t, p) <= allowed) {
        ok = true;
        break;
      }
    }
    if (!ok) return false;
  }
  return true;
}

class MusicApp extends StatefulWidget {
  const MusicApp({super.key});
  @override
  State<MusicApp> createState() => _MusicAppState();
}

class _MusicAppState extends State<MusicApp> with SingleTickerProviderStateMixin {
  final GlobalKey _boundaryKey = GlobalKey();
  late final AnimationController _ctrl;
  bool _dark = true;
  ui.Image? _oldImage;
  Offset _origin = Offset.zero;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _toggleTheme(Offset origin) async {
    if (_oldImage != null) return;
    final boundary =
        _boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final ratio = WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    final image = await boundary.toImage(pixelRatio: ratio);
    setState(() {
      _oldImage = image;
      _origin = origin;
      _dark = !_dark;
    });
    await _ctrl.forward(from: 0);
    if (mounted) setState(() => _oldImage = null);
  }

  ThemeData _buildTheme(Brightness b) {
    final dark = b == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      scaffoldBackgroundColor: dark ? const Color(0xFF0E0E10) : const Color(0xFFF5F5F7),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE53935), brightness: b),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Music',
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
      themeAnimationDuration: Duration.zero,
      builder: (context, child) {
        return Stack(
          children: [
            Positioned.fill(child: RepaintBoundary(key: _boundaryKey, child: child!)),
            if (_oldImage != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _ctrl,
                    builder: (context, _) => CustomPaint(
                      painter: RevealPainter(
                        _oldImage!,
                        _origin,
                        Curves.easeInOut.transform(_ctrl.value),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
      home: HomePage(onToggleTheme: _toggleTheme),
    );
  }
}

class RevealPainter extends CustomPainter {
  final ui.Image image;
  final Offset origin;
  final double t;
  RevealPainter(this.image, this.origin, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final corners = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];
    var maxR = 0.0;
    for (final c in corners) {
      maxR = max(maxR, (c - origin).distance);
    }
    final full = Path()..addRect(Offset.zero & size);
    final hole = Path()
      ..addOval(Rect.fromCircle(center: origin, radius: maxR * t));
    canvas.save();
    canvas.clipPath(Path.combine(PathOperation.difference, full, hole));
    paintImage(
      canvas: canvas,
      rect: Offset.zero & size,
      image: image,
      fit: BoxFit.fill,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant RevealPainter old) => true;
}

Color surfaceOf(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF1C1C20)
    : const Color(0xFFE6E6EB);

class Cover extends StatelessWidget {
  final Color color;
  final String? artworkUrl;
  final double radius;
  final double iconSize;
  const Cover({
    super.key,
    required this.color,
    this.artworkUrl,
    this.radius = 14,
    this.iconSize = 36,
  });

  Widget _fallback() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.52)!],
        ),
      ),
      child: Center(
        child: Icon(Icons.music_note_rounded, color: Colors.white70, size: iconSize),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final url = artworkUrl?.trim();
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: color,
        border: Border.all(
          color: dark
              ? Colors.white.withOpacity(0.08)
              : Colors.black.withOpacity(0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dark ? 0.28 : 0.10),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: (url != null && url.isNotEmpty)
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallback(),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      _fallback(),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: LinearProgressIndicator(
                          minHeight: 2,
                          value: progress.expectedTotalBytes != null
                              ? progress.cumulativeBytesLoaded /
                                  progress.expectedTotalBytes!
                              : null,
                        ),
                      ),
                    ],
                  );
                },
              )
            : _fallback(),
      ),
    );
  }
}

class Tile extends StatelessWidget {
  final Widget cover;
  final String? title;
  final String? subtitle;
  final VoidCallback onTap;
  const Tile({
    super.key,
    required this.cover,
    required this.onTap,
    this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final grey = Theme.of(context).colorScheme.onSurface.withOpacity(0.62);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 1, child: cover),
          if (title != null) ...[
            const SizedBox(height: 7),
            Text(
              title!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.2),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: grey, height: 1.2),
            ),
          ],
        ],
      ),
    );
  }
}

void showSoon(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Появится на следующем этапе')),
  );
}
class HomePage extends StatefulWidget {
  final Future<void> Function(Offset) onToggleTheme;
  const HomePage({super.key, required this.onToggleTheme});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<Song> _albums = [];
  final List<Song> _songs = List<Song>.from(initialSongs);
  final List<String> _history = ['Megadeth', 'Metallica', 'Queen'];
  final GlobalKey _themeBtnKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _hydrateArtworks();
  }

  Future<void> _hydrateArtworks() async {
    for (var i = 0; i < _songs.length; i++) {
      final s = _songs[i];
      if (s.artworkUrl != null) continue;
      final url = await CatalogService.lookupArtwork(s.title, s.artist);
      if (!mounted) return;
      if (url != null) {
        setState(() {
          _songs[i] = _songs[i].copyWith(artworkUrl: url);
        });
      }
    }
  }

  void _addHistory(String query) {
    final clean = query.trim();
    if (clean.isEmpty) return;
    setState(() {
      _history.removeWhere((e) => e.toLowerCase() == clean.toLowerCase());
      _history.insert(0, clean);
      if (_history.length > 10) {
        _history.removeLast();
      }
    });
  }

  void _addSongToLibrary(Song song) {
    final exists = _songs.any(
      (item) =>
          item.title.toLowerCase() == song.title.toLowerCase() &&
          item.artist.toLowerCase() == song.artist.toLowerCase(),
    );
    if (exists) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('«${song.title}» уже есть в библиотеке')),
      );
      return;
    }
    setState(() {
      _songs.insert(0, song);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Добавлено: ${song.title}')),
    );
  }

  Offset _btnCenter() {
    final box = _themeBtnKey.currentContext!.findRenderObject() as RenderBox;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  Future<void> _addAlbum() async {
    final controller = TextEditingController();
    final link = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Новый альбом'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Ссылка на альбом из YouTube Music'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Добавить'),
          ),
        ],
      ),
    );
    if (link == null || link.isEmpty) return;
    setState(() {
      _albums.insert(
        0,
        Song(
          title: 'Альбом ${_albums.length + 1}',
          artist: 'Альбом',
          color: HSVColor.fromAHSV(1, Random().nextInt(360).toDouble(), 0.55, 0.65).toColor(),
          isAlbum: true,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final items = [..._albums, ..._songs];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Material(
                      color: surfaceOf(context),
                      borderRadius: BorderRadius.circular(26),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(26),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SearchPage(
                              librarySongs: _songs,
                              history: _history,
                              onSearchSubmitted: _addHistory,
                              onAddSong: _addSongToLibrary,
                            ),
                          ),
                        ),
                        child: const SizedBox(
                          height: 52,
                          child: Row(
                            children: [
                              SizedBox(width: 16),
                              Icon(Icons.search),
                              SizedBox(width: 10),
                              Text('Поиск треков и исполнителей', style: TextStyle(fontSize: 15)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: () => widget.onToggleTheme(_btnCenter()),
                    child: Container(
                      key: _themeBtnKey,
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: surfaceOf(context)),
                      child: Icon(dark ? Icons.dark_mode : Icons.light_mode),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.68,
                ),
                itemCount: items.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Tile(
                      onTap: _addAlbum,
                      cover: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: surfaceOf(context),
                        ),
                        child: const Center(child: Icon(Icons.add, size: 40)),
                      ),
                    );
                  }
                  final s = items[i - 1];
                  return Tile(
                    title: s.title,
                    subtitle: s.isAlbum ? 'Альбом' : s.artist,
                    cover: Cover(color: s.color, artworkUrl: s.artworkUrl),
                    onTap: () {
                      if (s.isAlbum) {
                        showSoon(context);
                      } else {
                        final idx = _songs.indexOf(s);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PlayerPage(
                              songs: _songs,
                              index: idx >= 0 ? idx : 0,
                            ),
                          ),
                        );
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  final List<Song> librarySongs;
  final List<String> history;
  final ValueChanged<String> onSearchSubmitted;
  final ValueChanged<Song> onAddSong;

  const SearchPage({
    super.key,
    required this.librarySongs,
    required this.history,
    required this.onSearchSubmitted,
    required this.onAddSong,
  });

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _ctrl = TextEditingController();
  late List<String> _localHistory;
  List<Song> _remoteResults = const [];
  bool _loadingRemote = false;
  String _q = '';
  int _requestSeq = 0;

  static const List<String> _quickTags = [
    'Linkin Park',
    'Nirvana',
    'System of a Down',
    'Iron Maiden',
    'Soundgarden',
    'Slipknot',
  ];

  @override
  void initState() {
    super.initState();
    _localHistory = List<String>.from(widget.history);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _runQuery(String raw, {bool saveToHistory = false}) async {
    final trimmed = raw.trim();
    setState(() {
      _q = trimmed;
      if (trimmed.isEmpty) {
        _remoteResults = const [];
        _loadingRemote = false;
      } else {
        _loadingRemote = true;
      }
    });

    if (saveToHistory && trimmed.isNotEmpty) {
      widget.onSearchSubmitted(trimmed);
      setState(() {
        _localHistory.removeWhere((e) => e.toLowerCase() == trimmed.toLowerCase());
        _localHistory.insert(0, trimmed);
        if (_localHistory.length > 10) _localHistory.removeLast();
      });
    }

    if (trimmed.isEmpty) return;

    final seq = ++_requestSeq;
    final found = await CatalogService.searchSongs(trimmed);
    if (!mounted || seq != _requestSeq) return;
    setState(() {
      _remoteResults = found;
      _loadingRemote = false;
    });
  }

  void _applyTag(String tag) {
    _ctrl.text = tag;
    _ctrl.selection = TextSelection.fromPosition(TextPosition(offset: tag.length));
    _runQuery(tag, saveToHistory: true);
  }

  @override
  Widget build(BuildContext context) {
    final localMatches = _q.isEmpty
        ? const <Song>[]
        : widget.librarySongs.where((s) => fuzzyMatch(_q, s)).toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (v) => _runQuery(v, saveToHistory: false),
          onSubmitted: (v) => _runQuery(v, saveToHistory: true),
          decoration: const InputDecoration(
            hintText: 'Трек, группа или альбом...',
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (_q.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _ctrl.clear();
                _runQuery('', saveToHistory: false);
              },
            ),
        ],
      ),
      body: _q.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (_localHistory.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Недавние запросы',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _localHistory.clear());
                          widget.history.clear();
                        },
                        child: const Text('Очистить'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _localHistory
                        .map(
                          (item) => InputChip(
                            avatar: const Icon(Icons.history, size: 18),
                            label: Text(item),
                            onPressed: () => _applyTag(item),
                            onDeleted: () {
                              setState(() {
                                _localHistory.remove(item);
                                widget.history.remove(item);
                              });
                            },
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 20),
                ],
                const Text(
                  'Быстрый поиск',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _quickTags
                      .map(
                        (tag) => ActionChip(
                          label: Text(tag),
                          onPressed: () => _applyTag(tag),
                        ),
                      )
                      .toList(),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (localMatches.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Text(
                      'В библиотеке',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                  ...List.generate(localMatches.length, (i) {
                    final s = localMatches[i];
                    return ListTile(
                      leading: SizedBox(
                        width: 52,
                        height: 52,
                        child: Cover(
                          color: s.color,
                          artworkUrl: s.artworkUrl,
                          radius: 8,
                          iconSize: 22,
                        ),
                      ),
                      title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(s.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () {
                        widget.onSearchSubmitted(_q);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PlayerPage(songs: localMatches, index: i),
                          ),
                        );
                      },
                    );
                  }),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Row(
                    children: [
                      const Text(
                        'Каталог',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      if (_loadingRemote) ...[
                        const SizedBox(width: 10),
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!_loadingRemote && _remoteResults.isEmpty && localMatches.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('Ничего не найдено')),
                  ),
                ...List.generate(_remoteResults.length, (i) {
                  final s = _remoteResults[i];
                  return ListTile(
                    leading: SizedBox(
                      width: 52,
                      height: 52,
                      child: Cover(
                        color: s.color,
                        artworkUrl: s.artworkUrl,
                        radius: 8,
                        iconSize: 22,
                      ),
                    ),
                    title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(s.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      tooltip: 'Добавить в библиотеку',
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => widget.onAddSong(s),
                    ),
                    onTap: () {
                      widget.onSearchSubmitted(_q);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PlayerPage(songs: _remoteResults, index: i),
                        ),
                      );
                    },
                  );
                }),
              ],
            ),
    );
  }
}
class PlayerPage extends StatefulWidget {
  final List<Song> songs;
  final int index;
  const PlayerPage({super.key, required this.songs, required this.index});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> with SingleTickerProviderStateMixin {
  late final PageController _pages;
  late final AnimationController _progress;
  late int _current;
  bool _playing = true;

  int get _currentDurationSec => max(1, widget.songs[_current].durationSec);

  @override
  void initState() {
    super.initState();
    _current = widget.index.clamp(0, widget.songs.length - 1);
    _pages = PageController(viewportFraction: 1.0, initialPage: _current);
    _progress = AnimationController(
      vsync: this,
      duration: Duration(seconds: _currentDurationSec),
    );
    _progress.forward();
    _progress.addStatusListener((s) {
      if (s == AnimationStatus.completed && _current < widget.songs.length - 1) {
        _pages.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    _progress.dispose();
    super.dispose();
  }

  void _syncDurationForCurrent({bool resetProgress = true}) {
    _progress.duration = Duration(seconds: _currentDurationSec);
    if (resetProgress) {
      _progress.value = 0;
    }
    if (_playing) {
      _progress.forward(from: _progress.value);
    }
  }

  void _onPage(int i) {
    if (i == _current) return;
    setState(() => _current = i);
    _syncDurationForCurrent(resetProgress: true);
  }

  void _togglePlay() {
    setState(() => _playing = !_playing);
    if (_playing) {
      _progress.forward(from: _progress.value);
    } else {
      _progress.stop();
    }
  }

  void _resume() {
    if (_playing) {
      _progress.forward(from: _progress.value);
    }
  }

  String _fmt(double seconds) {
    final s = max(0, seconds.floor());
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.songs[_current];
    final bars = song.effectiveWave();
    final totalSec = _currentDurationSec;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final bg = theme.scaffoldBackgroundColor;
    final top = Color.lerp(song.color, bg, dark ? 0.55 : 0.75)!;
    final onSurface = theme.colorScheme.onSurface;

    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bg],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: widget.songs.length,
                  onPageChanged: _onPage,
                  itemBuilder: (context, i) {
                    final item = widget.songs[i];
                    final isCurrent = i == _current;
                    return AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: isCurrent ? 1.0 : 0.0,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: Cover(
                              color: item.color,
                              artworkUrl: item.artworkUrl,
                              radius: 22,
                              iconSize: 92,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  song.title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  song.artist,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 16, color: onSurface.withOpacity(0.65)),
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: LayoutBuilder(
                  builder: (context, c) {
                    void seek(Offset p) {
                      _progress.value = (p.dx / c.maxWidth).clamp(0.0, 1.0);
                    }

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => seek(d.localPosition),
                      onTapUp: (_) => _resume(),
                      onHorizontalDragUpdate: (d) => seek(d.localPosition),
                      onHorizontalDragEnd: (_) => _resume(),
                      child: AnimatedBuilder(
                        animation: _progress,
                        builder: (context, _) => CustomPaint(
                          size: Size(c.maxWidth, 56),
                          painter: WavePainter(
                            bars,
                            _progress.value,
                            onSurface,
                            onSurface.withOpacity(0.25),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                child: AnimatedBuilder(
                  animation: _progress,
                  builder: (context, _) {
                    final currentSec = _progress.value * totalSec;
                    return Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _fmt(currentSec),
                              style: TextStyle(fontSize: 12, color: onSurface.withOpacity(0.65)),
                            ),
                            Text(
                              _fmt(totalSec.toDouble()),
                              style: TextStyle(fontSize: 12, color: onSurface.withOpacity(0.65)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              iconSize: 36,
                              icon: const Icon(Icons.skip_previous),
                              onPressed: _current > 0
                                  ? () => _pages.previousPage(
                                        duration: const Duration(milliseconds: 350),
                                        curve: Curves.easeOut,
                                      )
                                  : null,
                            ),
                            const SizedBox(width: 16),
                            IconButton(
                              iconSize: 56,
                              icon: Icon(
                                _playing ? Icons.pause_circle_filled : Icons.play_circle_filled,
                              ),
                              onPressed: _togglePlay,
                            ),
                            const SizedBox(width: 16),
                            IconButton(
                              iconSize: 36,
                              icon: const Icon(Icons.skip_next),
                              onPressed: _current < widget.songs.length - 1
                                  ? () => _pages.nextPage(
                                        duration: const Duration(milliseconds: 350),
                                        curve: Curves.easeOut,
                                      )
                                  : null,
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class WavePainter extends CustomPainter {
  final List<double> bars;
  final double progress;
  final Color activeColor;
  final Color inactiveColor;

  WavePainter(this.bars, this.progress, this.activeColor, this.inactiveColor);

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;
    final count = bars.length;
    final step = size.width / count;
    final barWidth = max(2.0, step * 0.55);
    final activePaint = Paint()
      ..color = activeColor
      ..strokeCap = StrokeCap.round;
    final inactivePaint = Paint()
      ..color = inactiveColor
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < count; i++) {
      final frac = i / count;
      final paint = frac <= progress ? activePaint : inactivePaint;
      final h = max(6.0, bars[i] * size.height);
      final left = i * step + (step - barWidth) / 2;
      final top = (size.height - h) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, barWidth, h),
          const Radius.circular(4),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WavePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.inactiveColor != inactiveColor ||
      oldDelegate.bars != bars;
}

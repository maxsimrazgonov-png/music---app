import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

void main() => runApp(const MusicApp());

class Song {
  final String title;
  final String artist;
  final Color color;
  final bool isAlbum;
  const Song(this.title, this.artist, this.color, {this.isAlbum = false});
}

const List<Song> demoSongs = [
  Song('Kill the King', 'Megadeth', Color(0xFFB3261E)),
  Song('Master of Puppets', 'Metallica', Color(0xFF546E7A)),
  Song('Bohemian Rhapsody', 'Queen', Color(0xFF6A1B9A)),
  Song('Back in Black', 'AC/DC', Color(0xFF212121)),
  Song('Paranoid', 'Black Sabbath', Color(0xFF00695C)),
  Song('Holy Wars', 'Megadeth', Color(0xFFE65100)),
  Song('One', 'Metallica', Color(0xFF37474F)),
  Song('Highway to Hell', 'AC/DC', Color(0xFFC62828)),
  Song('Smoke on the Water', 'Deep Purple', Color(0xFF283593)),
  Song('Crazy Train', 'Ozzy Osbourne', Color(0xFF2E7D32)),
  Song('Symphony of Destruction', 'Megadeth', Color(0xFF4E342E)),
  Song('Enter Sandman', 'Metallica', Color(0xFF1565C0)),
];

// ---------- поиск с опечатками ----------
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

// ---------- приложение + анимация смены темы ----------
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

// ---------- общие виджеты ----------
Color surfaceOf(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF1C1C20)
    : const Color(0xFFE6E6EB);

class Cover extends StatelessWidget {
  final Color color;
  final double radius;
  final double iconSize;
  const Cover({super.key, required this.color, this.radius = 14, this.iconSize = 36});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.45)!],
        ),
      ),
      child: Center(child: Icon(Icons.music_note, color: Colors.white70, size: iconSize)),
    );
  }
}

class Tile extends StatelessWidget {
  final Widget cover;
  final String? title;
  final String? subtitle;
  final VoidCallback onTap;
  const Tile({super.key, required this.cover, required this.onTap, this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final grey = Theme.of(context).colorScheme.onSurface.withOpacity(0.6);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 1, child: cover),
          if (title != null) ...[
            const SizedBox(height: 6),
            Text(title!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Text(subtitle ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: grey)),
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

// ---------- главная ----------
class HomePage extends StatefulWidget {
  final Future<void> Function(Offset) onToggleTheme;
  const HomePage({super.key, required this.onToggleTheme});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<Song> _albums = [];
  final GlobalKey _themeBtnKey = GlobalKey();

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
          'Альбом ${_albums.length + 1}',
          'Альбом',
          HSVColor.fromAHSV(1, Random().nextInt(360).toDouble(), 0.55, 0.65).toColor(),
          isAlbum: true,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final items = [..._albums, ...demoSongs];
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
                          MaterialPageRoute(builder: (_) => const SearchPage()),
                        ),
                        child: const SizedBox(
                          height: 52,
                          child: Row(
                            children: [
                              SizedBox(width: 16),
                              Icon(Icons.search),
                              SizedBox(width: 10),
                              Text('Поиск', style: TextStyle(fontSize: 16)),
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
                    cover: Cover(color: s.color),
                    onTap: () {
                      if (s.isAlbum) {
                        showSoon(context);
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                PlayerPage(songs: demoSongs, index: demoSongs.indexOf(s)),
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

// ---------- поиск ----------
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final results = _q.trim().isEmpty
        ? <Song>[]
        : demoSongs.where((s) => fuzzyMatch(_q, s)).toList();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: TextField(
          autofocus: true,
          onChanged: (v) => setState(() => _q = v),
          decoration: const InputDecoration(hintText: 'Поиск', border: InputBorder.none),
        ),
      ),
      body: ListView.builder(
        itemCount: results.length,
        itemBuilder: (context, i) {
          final s = results[i];
          return ListTile(
            leading: SizedBox(
              width: 52,
              height: 52,
              child: Cover(color: s.color, radius: 8, iconSize: 22),
            ),
            title: Text(s.title),
            subtitle: Text(s.artist),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => PlayerPage(songs: results, index: i)),
            ),
          );
        },
      ),
    );
  }
}

// ---------- плеер ----------
class PlayerPage extends StatefulWidget {
  final List<Song> songs;
  final int index;
  const PlayerPage({super.key, required this.songs, required this.index});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> with SingleTickerProviderStateMixin {
  static const int _lengthSec = 210;
  late final PageController _pages;
  late final AnimationController _progress;
  late int _current;
  bool _playing = true;
  final Random _rnd = Random(7);
  late final List<double> _bars = List.generate(48, (_) => 0.2 + _rnd.nextDouble() * 0.8);

  @override
  void initState() {
    super.initState();
    _current = widget.index;
    _pages = PageController(viewportFraction: 0.78, initialPage: _current);
    _progress = AnimationController(vsync: this, duration: const Duration(seconds: _lengthSec));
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

  void _onPage(int i) {
    setState(() => _current = i);
    _progress.value = 0;
    if (_playing) _progress.forward();
  }

  void _togglePlay() {
    setState(() => _playing = !_playing);
    if (_playing) {
      _progress.forward();
    } else {
      _progress.stop();
    }
  }

  void _resume() {
    if (_playing) _progress.forward();
  }

  String _fmt(double seconds) {
    final s = seconds.floor();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.songs[_current];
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
                  itemBuilder: (context, i) => AnimatedPadding(
                    duration: const Duration(milliseconds: 250),
                    padding: EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: i == _current ? 8 : 34,
                    ),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Cover(color: widget.songs[i].color, radius: 20, iconSize: 90),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                song.title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                song.artist,
                style: TextStyle(fontSize: 16, color: onSurface.withOpacity(0.65)),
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
                            _bars,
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
                    final currentSec = _progress.value * _lengthSec;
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
                              _fmt(_lengthSec.toDouble()),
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

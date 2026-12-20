import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../prayer/prayer_calc.dart';
import '../prayer/prayer_screen.dart' show PrayerStore;
import '../theme.dart';

/// Athkar, duas and hadith. Every text comes unchanged from the Companion's data files (assets/data/companion,
/// built from the sources and checksums in its SOURCES.md; a test checks the checksums). The six large hadith
/// collections load a chapter at a time from a pinned copy of fawazahmed0/hadith-api and are then kept on the phone.

final _data = <String, dynamic>{};

/// One of the content files, decoded once and then kept.
Future<dynamic> loadContent(String name) async =>
    _data[name] ??= jsonDecode(await loadAssetText('assets/data/companion/$name.json'));

/// A bundled text file, decoded here (rootBundle.loadString hands large files to a background isolate, which
/// widget tests can't run).
Future<String> loadAssetText(String path) async => utf8.decode((await rootBundle.load(path)).buffer.asUint8List());

TextStyle arabicStyle(BuildContext c, {double size = 22}) =>
    TextStyle(fontFamily: Fonts.arabicUi, fontSize: size, height: 1.9, color: c.pal.ink);

Widget arabicText(BuildContext c, String s, {double size = 22, Key? key}) =>
    Text(s, key: key, textDirection: TextDirection.rtl, textAlign: TextAlign.right, style: arabicStyle(c, size: size));

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
}

/// Shows [build] with a content file once it is loaded (straight away if it already is).
Widget contentOf<T>(String name, Widget Function(T data) build) => _Content<T>(name: name, build: build);

class _Content<T> extends StatefulWidget {
  final String name;
  final Widget Function(T data) build;
  const _Content({super.key, required this.name, required this.build});
  @override
  State<_Content<T>> createState() => _ContentState<T>();
}

class _ContentState<T> extends State<_Content<T>> {
  Object? error;
  @override
  void initState() {
    super.initState();
    if (!_data.containsKey(widget.name)) {
      loadContent(widget.name).then((_) {
        if (mounted) setState(() {});
      }, onError: (Object e) {
        if (mounted) setState(() => error = e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (error != null) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text("Couldn't load this. $error")));
    final d = _data[widget.name];
    if (d == null) return const _Loading();
    return widget.build(d as T);
  }
}

Widget card(BuildContext c, {required Widget child, Key? key, EdgeInsets? padding}) => Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 12),
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.pal.paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.pal.line)),
      child: child,
    );

// ======================= Athkar =======================
class AthkarSet {
  final String id, name, ar;
  const AthkarSet(this.id, this.name, this.ar);
}

const athkarSets = [
  AthkarSet('morning', 'Morning', 'أذكار الصباح'),
  AthkarSet('evening', 'Evening', 'أذكار المساء'),
  AthkarSet('prayer', 'After prayer', 'أذكار بعد السلام'),
  AthkarSet('sleep', 'Before sleep', 'أذكار النوم'),
  AthkarSet('waking', 'On waking', 'أذكار الاستيقاظ'),
];

String todayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// Morning athkar from Fajr until Asr, evening from Asr until the next Fajr (by the hour if no location is set).
String athkarDefault(PrayerSettings? s, DateTime now) {
  if (s == null) return now.hour >= 15 || now.hour < 4 ? 'evening' : 'morning';
  final t = s.timesFor(dayOf(now));
  return !now.isBefore(t['asr']) || now.isBefore(t['fajr']) ? 'evening' : 'morning';
}

class AthkarScreen extends StatefulWidget {
  final DateTime Function() clock;
  const AthkarScreen({super.key, this.clock = DateTime.now});
  @override
  State<AthkarScreen> createState() => _AthkarScreenState();
}

class _AthkarScreenState extends State<AthkarScreen> {
  String? set;
  List<int>? left;
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    () async {
      prefs = await SharedPreferences.getInstance();
      final s = await PrayerStore.load();
      if (mounted) setState(() => set ??= athkarDefault(s, widget.clock()));
    }();
  }

  String get _key => 'athkar:${todayKey(widget.clock())}:$set';

  List<int> _left(List items) {
    if (left != null && left!.length == items.length) return left!;
    final saved = prefs?.getString(_key);
    final fresh = items.map((x) => ((x as Map)['count'] as int?) ?? 1).toList();
    if (saved != null) {
      final l = (jsonDecode(saved) as List).cast<int>();
      if (l.length == items.length) return left = l;
    }
    return left = fresh;
  }

  void _count(int i) {
    if (left![i] == 0) return;
    setState(() => left![i]--);
    prefs?.setString(_key, jsonEncode(left));
    HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    if (set == null) return const _Loading();
    final pal = context.pal;
    final s = athkarSets.firstWhere((x) => x.id == set);
    final counted = set == 'morning' || set == 'evening';
    return Scaffold(
      appBar: AppBar(title: const Text('Athkar', style: TextStyle(fontWeight: FontWeight.w700))),
      body: Column(children: [
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final x in athkarSets)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  key: ValueKey('set-${x.id}'),
                  label: Text(x.name),
                  selected: x.id == set,
                  onSelected: (_) => setState(() {
                    set = x.id;
                    left = null;
                  }),
                ),
              ),
          ]),
        ),
        Expanded(
          child: contentOf<Map<String, dynamic>>('athkar', (data) {
            final items = data[set] as List;
            final l = counted ? _left(items) : const <int>[];
            final done = l.where((n) => n == 0).length;
            return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              Center(child: Text(s.ar, style: TextStyle(fontFamily: Fonts.arabicUi, fontSize: 26, color: pal.frame))),
              if (counted) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(value: done / items.length, color: pal.gilt, backgroundColor: pal.line),
                const SizedBox(height: 4),
                Text(done == items.length ? 'All done. May Allah accept it from you.' : '$done of ${items.length} done',
                    key: const ValueKey('progress'), textAlign: TextAlign.center, style: TextStyle(color: pal.muted)),
              ] else
                Text('${items.length} remembrances from Hisn al-Muslim.', textAlign: TextAlign.center, style: TextStyle(color: pal.muted)),
              const SizedBox(height: 12),
              for (var i = 0; i < items.length; i++) _dhikr(context, items[i] as Map<String, dynamic>, i, counted ? l[i] : null),
              if (counted)
                OutlinedButton(
                  key: const ValueKey('resetAthkar'),
                  onPressed: () {
                    setState(() => left = items.map((x) => ((x as Map)['count'] as int?) ?? 1).toList());
                    prefs?.setString(_key, jsonEncode(left));
                  },
                  child: const Text('Start again'),
                ),
            ]);
          }),
        ),
      ]),
    );
  }

  Widget _dhikr(BuildContext c, Map<String, dynamic> x, int i, int? left) {
    final pal = c.pal;
    final count = (x['count'] as int?) ?? 1;
    return Opacity(
      opacity: left == 0 ? .55 : 1,
      child: card(c, key: ValueKey('dhikr-$i'), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        arabicText(c, x['ar'] as String, key: ValueKey('dhikr-ar-$i')),
        const SizedBox(height: 8),
        Text(x['en'] as String),
        if ((x['tr'] as String?)?.isNotEmpty ?? false)
          ExpansionTile(tilePadding: EdgeInsets.zero, title: const Text('Transliteration'), children: [Text(x['tr'] as String, style: const TextStyle(fontStyle: FontStyle.italic))]),
        if ((x['virtue'] as String?)?.isNotEmpty ?? false)
          ExpansionTile(tilePadding: EdgeInsets.zero, title: const Text('Virtue and source'), children: [
            Text(x['virtue'] as String),
            const SizedBox(height: 6),
            Text(x['ref'] as String, style: TextStyle(color: pal.muted, fontSize: 12.5)),
          ])
        else
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(x['ref'] as String, style: TextStyle(color: pal.muted, fontSize: 12.5))),
        if (left != null)
          Row(children: [
            Text(count > 1 ? '$count times' : 'Once', style: TextStyle(color: pal.muted)),
            const Spacer(),
            SizedBox(
              width: 64,
              height: 64,
              child: FilledButton(
                key: ValueKey('count-$i'),
                style: FilledButton.styleFrom(shape: const CircleBorder(), padding: EdgeInsets.zero, backgroundColor: left == 0 ? pal.gilt : pal.frame),
                onPressed: () => _count(i),
                child: left == 0 ? const Icon(Icons.check) : Text('$left', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
      ])),
    );
  }
}

// ======================= Duas =======================
class DuasScreen extends StatefulWidget {
  const DuasScreen({super.key});
  @override
  State<DuasScreen> createState() => _DuasScreenState();
}

class _DuasScreenState extends State<DuasScreen> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Duas', style: TextStyle(fontWeight: FontWeight.w700))),
      body: contentOf<Map<String, dynamic>>('duas', (d) {
        final cats = (d['categories'] as List).cast<Map<String, dynamic>>();
        final all = [
          for (final c in cats)
            for (final ch in (c['chapters'] as List).cast<Map<String, dynamic>>())
              (c, ch, '${ch['name']} ${c['name']} ${(ch['items'] as List).map((i) => i['en']).join(' ')}'.toLowerCase())
        ];
        final words = q.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
        final hits = words.isEmpty ? <(Map<String, dynamic>, Map<String, dynamic>, String)>[] : all.where((x) => words.every(x.$3.contains)).toList()
          ..sort((a, b) => ((b.$2['name'] as String).toLowerCase().contains(q.toLowerCase()) ? 1 : 0) - ((a.$2['name'] as String).toLowerCase().contains(q.toLowerCase()) ? 1 : 0));
        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          const Text('From Hisn al-Muslim, the Fortress of the Muslim, with the source of each.'),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('duaSearch'),
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search: travel, rain, anxiety…', border: OutlineInputBorder()),
            onChanged: (v) => setState(() => q = v),
          ),
          const SizedBox(height: 12),
          if (words.isNotEmpty) ...[
            Text('${hits.length} ${hits.length == 1 ? 'chapter' : 'chapters'}', key: const ValueKey('duaHits')),
            for (final h in hits.take(60))
              ListTile(title: Text(h.$2['name'] as String), subtitle: Text(h.$1['name'] as String), onTap: () => _openChapter(context, h.$1, h.$2)),
          ] else ...[
            card(context,
                key: const ValueKey('names'),
                child: InkWell(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _NamesScreen(names: (d['names'] as List).cast<Map<String, dynamic>>()))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('أسماء الله الحسنى', textDirection: TextDirection.rtl, style: arabicStyle(context, size: 22)),
                    const Text('The 99 Names of Allah', style: TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                )),
            for (final c in cats)
              ListTile(
                key: ValueKey('cat-${c['id']}'),
                title: Text(c['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${(c['chapters'] as List).length} chapters'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _CategoryScreen(cat: c))),
              ),
          ],
        ]);
      }),
    );
  }
}

void _openChapter(BuildContext context, Map<String, dynamic> cat, Map<String, dynamic> ch) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => _ChapterScreen(cat: cat, ch: ch)));

class _CategoryScreen extends StatelessWidget {
  final Map<String, dynamic> cat;
  const _CategoryScreen({required this.cat});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(cat['name'] as String)),
        body: ListView(children: [
          for (final ch in (cat['chapters'] as List).cast<Map<String, dynamic>>())
            ListTile(
                key: ValueKey('ch-${ch['id']}'),
                title: Text(ch['name'] as String),
                subtitle: Text('${(ch['items'] as List).length} ${(ch['items'] as List).length == 1 ? 'dua' : 'duas'}'),
                onTap: () => _openChapter(context, cat, ch)),
        ]),
      );
}

class _ChapterScreen extends StatelessWidget {
  final Map<String, dynamic> cat, ch;
  const _ChapterScreen({required this.cat, required this.ch});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(ch['name'] as String)),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          for (final it in (ch['items'] as List).cast<Map<String, dynamic>>())
            card(context,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  arabicText(context, it['ar'] as String, key: ValueKey('dua-ar-${it['id']}')),
                  const SizedBox(height: 8),
                  Text(it['en'] as String),
                  const SizedBox(height: 6),
                  Text(it['ref'] as String, style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
                ])),
        ]),
      );
}

class _NamesScreen extends StatelessWidget {
  final List<Map<String, dynamic>> names;
  const _NamesScreen({required this.names});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('The 99 Names of Allah')),
        body: ListView.builder(
          itemCount: names.length,
          itemBuilder: (c, i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(children: [
              SizedBox(width: 32, child: Text('${i + 1}')),
              Expanded(child: Text(names[i]['en'] as String)),
              const SizedBox(width: 8),
              Flexible(child: Text(names[i]['ar'] as String, key: ValueKey('name-$i'), textDirection: TextDirection.rtl, style: arabicStyle(c, size: 22))),
            ]),
          ),
        ),
      );
}

// ======================= Hadith =======================
const hadithSha = 'df57907be35291c91ad6a6691180e22ca9920784';
const hadithCdn = [
  'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@$hadithSha/editions/',
  'https://raw.githubusercontent.com/fawazahmed0/hadith-api/$hadithSha/editions/',
];
const _sahih = {'bukhari': 'Sahih al-Bukhari', 'muslim': 'Sahih Muslim'};

int dayNumber(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

/// A chapter of a large collection: from the phone if it was opened before, otherwise from the pinned source.
Future<Map<String, dynamic>> fetchSection(String lang, String book, int n, {http.Client? client}) async {
  final dir = Directory('${(await getApplicationSupportDirectory()).path}/hadith');
  final f = File('${dir.path}/$lang-$book-$n.json');
  if (await f.exists()) return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
  Object? err;
  final c = client ?? http.Client();
  for (final base in hadithCdn) {
    try {
      final r = await c.get(Uri.parse('$base$lang-$book/sections/$n.min.json'));
      if (r.statusCode == 200) {
        await dir.create(recursive: true);
        await f.writeAsString(r.body);
        return jsonDecode(r.body) as Map<String, dynamic>;
      }
      err = 'HTTP ${r.statusCode}';
    } catch (e) {
      err = e;
    }
  }
  throw Exception("Couldn't load this chapter ($err). Check your connection and try again.");
}

class HadithScreen extends StatelessWidget {
  final DateTime Function() clock;
  const HadithScreen({super.key, this.clock = DateTime.now});
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Scaffold(
      appBar: AppBar(title: const Text('Hadith', style: TextStyle(fontWeight: FontWeight.w700))),
      body: contentOf<Map<String, dynamic>>('hadith-forty', (forty) {
        final nawawi = (forty['nawawi']['hadiths'] as List).cast<Map<String, dynamic>>();
        final daily = nawawi[dayNumber(clock()) % nawawi.length];
        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          card(context,
              key: const ValueKey('daily'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Hadith of the day · An-Nawawi ${daily['n']}', style: TextStyle(color: pal.gilt, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(daily['en'] as String),
              ])),
          const Text('Collections saved on this phone', style: TextStyle(fontWeight: FontWeight.w700)),
          for (final k in ['nawawi', 'qudsi'])
            ListTile(
              key: ValueKey('forty-$k'),
              title: Text(forty[k]['name'] as String),
              subtitle: Text('${(forty[k]['hadiths'] as List).length} hadith'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _HadithList(book: k, title: forty[k]['name'] as String, hadiths: (forty[k]['hadiths'] as List).cast<Map<String, dynamic>>()))),
            ),
          const SizedBox(height: 8),
          const Text('The six books and the Muwatta', style: TextStyle(fontWeight: FontWeight.w700)),
          const Text('Each chapter downloads when you open it, then stays on your phone.', style: TextStyle(fontSize: 12.5)),
          contentOf<List<dynamic>>('hadith-books', (books) => Column(children: [
                for (final b in books.cast<Map<String, dynamic>>())
                  ListTile(
                    key: ValueKey('book-${b['id']}'),
                    title: Text(b['name'] as String),
                    subtitle: Text('${(b['sections'] as List).length} chapters'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _BookScreen(book: b))),
                  ),
              ])),
        ]);
      }),
    );
  }
}

Widget gradesOf(BuildContext c, String book, List? grades) {
  final pal = c.pal;
  Widget chip(String g, String by) {
    final low = g.toLowerCase();
    final weak = RegExp(r'(da.?if|daif|weak|munkar|mawdu|fabricat|shadh|batil)').hasMatch(low);
    final ok = !weak && RegExp(r'(sahih|hasan)').hasMatch(low);
    return Container(
      margin: const EdgeInsets.only(top: 6, right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: weak ? Colors.red.withValues(alpha: .12) : ok ? pal.frame.withValues(alpha: .12) : pal.chip, borderRadius: BorderRadius.circular(999)),
      child: Text.rich(TextSpan(children: [TextSpan(text: g, style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: ' · $by')]),
          style: const TextStyle(fontSize: 12.5)),
    );
  }

  if (grades != null && grades.isNotEmpty) {
    return Wrap(children: [for (final g in grades.cast<Map<String, dynamic>>()) chip('${g['grade']}', '${g['name']}')]);
  }
  if (_sahih[book] != null) return Wrap(children: [chip('Sahih', 'in ${_sahih[book]}')]);
  return const SizedBox.shrink();
}

Widget hadithCard(BuildContext c, String book, Map<String, dynamic> h, String? ar) => card(c,
    key: ValueKey('hadith-${h['hadithnumber'] ?? h['n']}'),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Hadith ${h['hadithnumber'] ?? h['n']}', style: TextStyle(color: c.pal.gilt, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text('${h['text'] ?? h['en']}'),
      if (ar != null && ar.trim().isNotEmpty)
        ExpansionTile(tilePadding: EdgeInsets.zero, title: const Text('Arabic'), children: [arabicText(c, ar, size: 19)]),
      gradesOf(c, book, h['grades'] as List?),
    ]));

class _HadithList extends StatelessWidget {
  final String book, title;
  final List<Map<String, dynamic>> hadiths;
  const _HadithList({required this.book, required this.title, required this.hadiths});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: hadiths.length,
          itemBuilder: (c, i) => hadithCard(c, book, hadiths[i], hadiths[i]['ar'] as String?),
        ),
      );
}

class _BookScreen extends StatefulWidget {
  final Map<String, dynamic> book;
  const _BookScreen({required this.book});
  @override
  State<_BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<_BookScreen> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final secs = (widget.book['sections'] as List).cast<Map<String, dynamic>>().where((s) => (s['name'] as String).toLowerCase().contains(q.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.book['name'] as String)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Find a chapter', border: OutlineInputBorder()), onChanged: (v) => setState(() => q = v)),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: secs.length,
            itemBuilder: (c, i) => ListTile(
              title: Text('${secs[i]['n']}. ${secs[i]['name']}'),
              onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => _SectionScreen(book: widget.book, section: secs[i]))),
            ),
          ),
        ),
      ]),
    );
  }
}

class _SectionScreen extends StatefulWidget {
  final Map<String, dynamic> book, section;
  const _SectionScreen({required this.book, required this.section});
  @override
  State<_SectionScreen> createState() => _SectionScreenState();
}

class _SectionScreenState extends State<_SectionScreen> {
  late Future<List<Map<String, dynamic>?>> f = _load();
  Future<List<Map<String, dynamic>?>> _load() {
    final id = widget.book['id'] as String, n = widget.section['n'] as int;
    return Future.wait([fetchSection('eng', id, n), fetchSection('ara', id, n).then<Map<String, dynamic>?>((x) => x).catchError((_) => null)]);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.book['id'] as String;
    return Scaffold(
      appBar: AppBar(title: Text(widget.section['name'] as String)),
      body: FutureBuilder<List<Map<String, dynamic>?>>(
        future: f,
        builder: (c, s) {
          if (s.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${s.error}'.replaceFirst('Exception: ', ''), textAlign: TextAlign.center),
                  TextButton(onPressed: () => setState(() => f = _load()), child: const Text('Try again')),
                ]),
              ),
            );
          }
          if (!s.hasData) return const _Loading();
          final en = s.data![0]!, ar = s.data![1];
          final arBy = {for (final h in ((ar?['hadiths'] as List?) ?? []).cast<Map<String, dynamic>>()) h['hadithnumber']: h['text'] as String?};
          final list = (en['hadiths'] as List).cast<Map<String, dynamic>>().where((h) => '${h['text'] ?? ''}'.trim().isNotEmpty).toList();
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (c, i) => hadithCard(c, id, list[i], arBy[list[i]['hadithnumber']]),
          );
        },
      ),
    );
  }
}

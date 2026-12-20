import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'meta.dart';

/// One ayah: surah and ayah number.
class AyahRef {
  final int s, a;
  const AyahRef(this.s, this.a);
  String get key => '$s:$a';
  @override
  bool operator ==(Object o) => o is AyahRef && o.s == s && o.a == a;
  @override
  int get hashCode => s * 1000 + a;
  static AyahRef parse(String k) {
    final p = k.split(':');
    return AyahRef(int.parse(p[0]), int.parse(p[1]));
  }
}

/// The Uthmani text of the Madani Mushaf and its 604 pages.
///
/// The text is the app's bundled file (assets/data/uthmani-hafs.json), byte for byte the same file the web app
/// uses, which its tests check letter for letter against the King Fahd Complex's text. It is shown exactly as
/// stored: nothing here changes a character.
class QuranData {
  static const pageCount = 604;
  final Map<int, List<String>> _ayat;
  final List<List<AyahRef>> pages; // pages[p] for p in 1..604; pages[0] is empty
  final Map<String, int> ayahPage;
  final Map<String, int> ayahJuz;
  final Map<String, int> ayahQuarter; // 0..239
  final List<int> pageJuz; // pageJuz[p]
  final List<int> juzStart; // juzStart[j] for j in 1..30
  final List<int> surahStart; // surahStart[s]

  QuranData._(this._ayat, this.pages, this.ayahPage, this.ayahJuz, this.ayahQuarter, this.pageJuz, this.juzStart,
      this.surahStart);

  String text(int s, int a) => _ayat[s]![a - 1];
  String get basmala => _ayat[1]![0];

  static Future<QuranData> load() async {
    Future<String> text(String path) async => utf8.decode((await rootBundle.load(path)).buffer.asUint8List());
    final uth = await text('assets/data/uthmani-hafs.json');
    final map = await text('assets/data/madani-pages.json');
    return QuranData.parse(uth, map);
  }

  factory QuranData.parse(String uthmaniJson, String pageMapJson) {
    final raw = (jsonDecode(uthmaniJson) as Map<String, dynamic>)['ayat'] as Map<String, dynamic>;
    final ayat = <int, List<String>>{};
    for (var s = 1; s <= 114; s++) {
      final list = (raw['$s'] as List).cast<String>();
      if (list.length != surahAyat[s - 1]) throw FormatException('surah $s has ${list.length} ayat');
      ayat[s] = list;
    }
    final pageOf = ((jsonDecode(pageMapJson) as Map<String, dynamic>)['pages'] as List).cast<int>();
    if (pageOf.length != 6236) throw const FormatException('page map is incomplete');
    final pages = List.generate(pageCount + 1, (_) => <AyahRef>[]);
    final ayahPage = <String, int>{}, ayahJuz = <String, int>{}, ayahQuarter = <String, int>{};
    var i = 0, j = 0, q = 0;
    for (var s = 1; s <= 114; s++) {
      for (var a = 1; a <= surahAyat[s - 1]; a++) {
        final r = AyahRef(s, a), p = pageOf[i++];
        if (p < 1 || p > pageCount) throw FormatException('no page for ${r.key}');
        pages[p].add(r);
        ayahPage[r.key] = p;
        if (j < 30 && juzFirst[j] == r.key) j++;
        if (q < 240 && quarters[q] == r.key) q++;
        ayahJuz[r.key] = j;
        ayahQuarter[r.key] = q - 1;
      }
    }
    if (ayahPage['2:255'] != 42 || ayahPage['114:1'] != 604 || ayahPage['2:1'] != 2) {
      throw const FormatException('page map does not match the 604-page Madani Mushaf');
    }
    final pageJuz = List.filled(pageCount + 1, 1);
    for (var p = 1; p <= pageCount; p++) {
      final js = pages[p].map((r) => ayahJuz[r.key]!);
      pageJuz[p] = js.isEmpty ? pageJuz[p - 1] : js.reduce((x, y) => x > y ? x : y);
    }
    final juzStart = List.filled(31, 1);
    for (var k = 0; k < 30; k++) {
      juzStart[k + 1] = ayahPage[juzFirst[k]]!;
    }
    final surahStart = List.filled(115, 1);
    for (var s = 1; s <= 114; s++) {
      surahStart[s] = ayahPage['$s:1']!;
    }
    return QuranData._(ayat, pages, ayahPage, ayahJuz, ayahQuarter, pageJuz, juzStart, surahStart);
  }

  /// "Juz 3 · ½" style caption: the part of the juz the page reaches.
  String juzCaption(int p) {
    final j = pageJuz[p];
    final list = pages[p];
    if (list.isEmpty) return 'Juz $j';
    final q = ayahQuarter[list.last.key]!;
    final h = q ~/ 8 + 1 == j ? (q % 8) ~/ 2 : 0;
    return 'Juz $j${h > 0 ? ' · ${const ['', '¼', '½', '¾'][h]}' : ''}';
  }

  List<int> surahsOn(int p) => pages[p].map((r) => r.s).toSet().toList();
}

const _arDigits = '٠١٢٣٤٥٦٧٨٩';

/// Western digits to Arabic-Indic digits (١٢٣), as printed in the Mushaf.
String arabicNumber(int n) => n.toString().split('').map((d) => _arDigits[int.parse(d)]).join();

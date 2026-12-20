// The Quran text in the app is exactly the verified text, and the page map is the 604-page Madani Mushaf.
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/quran/meta.dart';
import 'package:noor/quran/quran_data.dart';

final repo = Directory.current.parent; // tests run in flutter/; the web app and its verified data are one level up

void main() {
  test('the bundled Uthmani text is byte for byte the verified file the web app uses', () {
    final mine = File('assets/data/uthmani-hafs.json').readAsBytesSync();
    final web = File('${repo.path}/data/uthmani-hafs.json').readAsBytesSync();
    expect(mine, web);
    // and it is the recorded file (data/SOURCES.sha256), whose letters the web app's tests check against King Fahd's
    final recorded = File('${repo.path}/data/SOURCES.sha256')
        .readAsLinesSync()
        .firstWhere((l) => l.endsWith('data/uthmani-hafs.json'))
        .split(RegExp(r'\s+'))
        .first;
    expect(sha256.convert(mine).toString(), recorded);
  });

  test('surah names, ayah counts, juz starts and hizb quarters match the web app exactly', () {
    final app = File('${repo.path}/app.js').readAsStringSync();
    List<dynamic> js(String name) =>
        jsonDecode(RegExp('^const $name = (.*?);\\s*\$', multiLine: true).firstMatch(app)!.group(1)!) as List;
    expect(surahAyat, js('SURAH_N'));
    expect(juzFirst, js('JUZ_FIRST'));
    expect(quarters, js('QUARTERS'));
    final en = RegExp(r'^const SURAH_EN = "(.*?)"\.split', multiLine: true).firstMatch(app)!.group(1)!.split('|');
    expect(surahEn, en);
    final ar = RegExp(r'^const SURAH_AR = "(.*?)"\.split', multiLine: true)
        .firstMatch(app)!
        .group(1)!
        .split(' ')
        .map((x) => x.replaceAll('_', ' '))
        .toList();
    expect(surahAr, ar);
    expect(surahAyat.fold<int>(0, (a, b) => a + b), 6236);
  });

  late QuranData d;
  setUpAll(() {
    d = QuranData.parse(File('assets/data/uthmani-hafs.json').readAsStringSync(),
        File('assets/data/madani-pages.json').readAsStringSync());
  });

  test('page map: every ayah on exactly one page, in order, every page has ayat', () {
    final seen = <String>{};
    for (var p = 1; p <= 604; p++) {
      expect(d.pages[p], isNotEmpty, reason: 'page $p');
      for (final r in d.pages[p]) {
        expect(seen.add(r.key), isTrue, reason: 'duplicate ${r.key}');
      }
    }
    expect(seen.length, 6236);
  });

  test('page map: known pages of the printed Madani Mushaf', () {
    const known = {
      '1:1': 1, '2:1': 2, '2:142': 22, '2:255': 42, '3:1': 50, '18:1': 293, '36:1': 440,
      '55:1': 531, '67:1': 562, '78:1': 582, '114:1': 604,
    };
    known.forEach((k, p) => expect(d.ayahPage[k], p, reason: k));
    expect(d.juzStart.sublist(1, 4), [1, 22, 42]);
    expect(d.juzStart[30], 582);
    expect(d.pageJuz[604], 30);
  });

  test('text: every ayah is returned exactly as stored', () {
    final raw = (jsonDecode(File('assets/data/uthmani-hafs.json').readAsStringSync())['ayat']) as Map<String, dynamic>;
    for (var s = 1; s <= 114; s++) {
      for (var a = 1; a <= surahAyat[s - 1]; a++) {
        expect(d.text(s, a), (raw['$s'] as List)[a - 1], reason: '$s:$a');
      }
    }
    expect(d.basmala, (raw['1'] as List)[0]);
  });

  test('juz captions name the part of the juz a page reaches', () {
    expect(d.juzCaption(1), 'Juz 1');
    expect(d.juzCaption(604), contains('Juz 30'));
    expect(arabicNumber(604), '٦٠٤');
  });
}

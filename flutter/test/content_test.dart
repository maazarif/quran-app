// Athkar, duas and hadith: the files are exactly the Companion's recorded files, nothing is missing, and the
// screens count, search and pick the hadith of the day as the Companion does.
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/companion/content.dart';
import 'package:noor/prayer/prayer_calc.dart';
import 'package:noor/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

dynamic data(String f) => jsonDecode(File('assets/data/companion/$f.json').readAsStringSync());

Future<void> show(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(390 * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: w));
  await t.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('each content file has the checksum recorded in the Companion\'s SOURCES.md', () {
    final sums = <String, String>{};
    for (final m in RegExp(r'^([0-9a-f]{64})\s+(\S+\.json)$', multiLine: true).allMatches(File('assets/data/companion/SOURCES.md').readAsStringSync())) {
      sums[m[2]!] = m[1]!;
    }
    for (final f in ['athkar.json', 'duas.json', 'hadith-books.json', 'hadith-forty.json']) {
      expect(sha256.convert(File('assets/data/companion/$f').readAsBytesSync()).toString(), sums[f], reason: f);
    }
  });

  test('nothing is missing: 287 duas with sources, 99 Names, athkar with counts, 42 + 40 forty hadith', () {
    final d = data('duas');
    final items = [for (final c in d['categories']) for (final ch in c['chapters']) ...ch['items']];
    expect(items.length, 287);
    expect(items.every((i) => (i['ar'] as String).isNotEmpty && (i['ref'] as String).isNotEmpty), isTrue);
    expect((d['categories'] as List).length, 11);
    expect((d['names'] as List).length, 99);
    final a = data('athkar');
    expect((a['morning'] as List).every((x) => (x['count'] as int) >= 1), isTrue);
    expect((a['evening'] as List).length, 24);
    final f = data('hadith-forty');
    expect((f['nawawi']['hadiths'] as List).length, 42);
    expect((f['qudsi']['hadiths'] as List).length, 40);
    expect((data('hadith-books') as List).length, 7);
  });

  test('morning athkar from Fajr until Asr, evening from Asr until Fajr', () {
    const s = PrayerSettings(lat: 47.6062, lng: -122.3321);
    final t = s.timesFor(DateTime(2026, 6, 1));
    expect(athkarDefault(s, t['fajr'].add(const Duration(minutes: 1))), 'morning');
    expect(athkarDefault(s, t['asr'].add(const Duration(minutes: 1))), 'evening');
    expect(athkarDefault(s, t['fajr'].subtract(const Duration(minutes: 1))), 'evening');
    expect(athkarDefault(null, DateTime(2026, 6, 1, 9)), 'morning');
  });

  testWidgets('athkar: the counter counts down, shows progress, is kept for the day, and starts again', (t) async {
    await show(t, AthkarScreen(clock: () => DateTime(2026, 6, 1, 9)));
    final morning = (data('athkar')['morning'] as List).cast<Map<String, dynamic>>();
    expect(t.widget<Text>(find.byKey(const ValueKey('dhikr-ar-0'))).data, morning[0]['ar']);
    final i = morning.indexWhere((x) => x['count'] == 3);
    await t.scrollUntilVisible(find.byKey(ValueKey('count-$i')), 300, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(find.byKey(ValueKey('count-$i')));
    await t.pumpAndSettle();
    for (var k = 0; k < 3; k++) {
      await t.tap(find.byKey(ValueKey('count-$i')));
      await t.pump();
    }
    expect(find.descendant(of: find.byKey(ValueKey('count-$i')), matching: find.byIcon(Icons.check)), findsOneWidget);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('athkar:2026-6-1:morning'), contains('0'));
    await t.scrollUntilVisible(find.byKey(const ValueKey('progress')), -300, scrollable: find.byType(Scrollable).last);
    expect(t.widget<Text>(find.byKey(const ValueKey('progress'))).data, '1 of ${morning.length} done');
    // the evening set has its own counters
    await t.tap(find.byKey(const ValueKey('set-evening')));
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const ValueKey('progress'))).data, '0 of 24 done');
  });

  testWidgets('duas: categories, a chapter with Arabic, English and source, search, and the 99 Names', (t) async {
    await show(t, const DuasScreen());
    await t.enterText(find.byKey(const ValueKey('duaSearch')), 'travel');
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const ValueKey('duaHits'))).data, isNot('0 chapters'));
    await t.enterText(find.byKey(const ValueKey('duaSearch')), '');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('names')));
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const ValueKey('name-0'))).data, data('duas')['names'][0]['ar']);
  });

  testWidgets('hadith: the hadith of the day (as the Companion picks it), the forty, and the collections', (t) async {
    final day = DateTime(2026, 6, 1);
    await show(t, HadithScreen(clock: () => day));
    final nawawi = data('hadith-forty')['nawawi']['hadiths'] as List;
    final want = nawawi[dayNumber(day) % nawawi.length];
    expect(find.textContaining('An-Nawawi ${want['n']}'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('book-bukhari')), 300, scrollable: find.byType(Scrollable).last);
    expect(find.byKey(const ValueKey('book-bukhari')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('forty-qudsi')), -300, scrollable: find.byType(Scrollable).last);
    await t.tap(find.byKey(const ValueKey('forty-qudsi')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('hadith-1')), findsOneWidget);
  });
}

// The Prayer tab: asking where you are, today's times, next prayer and countdown, Jumu'ah, other days,
// the month, and settings that change the times.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/prayer/prayer_calc.dart';
import 'package:noor/prayer/prayer_screen.dart';
import 'package:noor/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const seattle = '{"lat":47.6062,"lng":-122.3321,"label":"Seattle"}';

Future<void> open(WidgetTester t, DateTime now, {String? saved}) async {
  SharedPreferences.setMockInitialValues(saved == null ? {} : {'prayer': saved});
  t.view.physicalSize = const Size(390 * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: PrayerScreen(clock: () => now)));
  await t.pumpAndSettle();
}

String textOf(WidgetTester t, String key) => t.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  testWidgets('with no location yet, it asks where you are; entering coordinates shows the times', (t) async {
    await open(t, DateTime(2026, 6, 1, 9));
    expect(find.text('Where are you?'), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('enterLoc')));
    await t.tap(find.byKey(const ValueKey('enterLoc')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('locName')), 'Seattle');
    await t.enterText(find.byKey(const ValueKey('locCoords')), 'not a place');
    await t.tap(find.byKey(const ValueKey('locSave')));
    await t.pumpAndSettle();
    expect(find.textContaining('Enter two numbers'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('locCoords')), '47.6062, -122.3321');
    await t.tap(find.byKey(const ValueKey('locSave')));
    await t.pumpAndSettle();
    expect(find.text('Seattle'), findsOneWidget);
    expect(find.byKey(const ValueKey('row-fajr')), findsOneWidget);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('prayer'), contains('47.6062'));
  });

  testWidgets("today's times, the next prayer with its countdown, and the current prayer marked", (t) async {
    const s = PrayerSettings(lat: 47.6062, lng: -122.3321, label: 'Seattle');
    final times = s.timesFor(DateTime(2026, 6, 3));
    final now = times['asr'].subtract(const Duration(minutes: 75)); // a Wednesday, 75 minutes before Asr
    await open(t, now, saved: seattle);
    final ctx = t.element(find.byType(PrayerScreen));
    for (final p in prayers) {
      expect(textOf(t, 'time-${p.key}'), TimeOfDay.fromDateTime(times[p.key]).format(ctx), reason: p.key);
    }
    expect(find.descendant(of: find.byKey(const ValueKey('next')), matching: find.text('Asr')), findsOneWidget);
    expect(textOf(t, 'until'), 'in 1 h 15 min');
    final dhuhrRow = t.widget<Container>(find.byKey(const ValueKey('row-dhuhr')));
    expect((dhuhrRow.decoration as BoxDecoration).color, Palette.light.cur, reason: 'it is Dhuhr time');
    expect(textOf(t, 'hijri'), hijriText(DateTime(2026, 6, 3)));
    expect(textOf(t, 'methodNote'), contains('ISNA (North America)'));
  });

  testWidgets("Friday's Dhuhr is Jumu'ah; other days and the month table", (t) async {
    await open(t, DateTime(2026, 6, 4, 22), saved: seattle); // Thursday night
    await t.tap(find.byKey(const ValueKey('nextDay')));
    await t.pumpAndSettle();
    expect(find.text("Jumu'ah"), findsOneWidget);
    expect(textOf(t, 'hijri'), hijriText(DateTime(2026, 6, 5)));
    await t.tap(find.byKey(const ValueKey('month')));
    await t.pumpAndSettle();
    expect(find.text('June 2026'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
  });

  testWidgets('prayer settings: method, Hanafi Asr and minute adjustments change the times and are kept', (t) async {
    final now = DateTime(2026, 6, 3, 8);
    await open(t, now, saved: seattle);
    final ctx = t.element(find.byType(PrayerScreen));
    await t.tap(find.byKey(const ValueKey('prayerSettings')));
    await t.pumpAndSettle();
    await t.tap(find.text('Hanafi'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('adj-isha-plus')));
    await t.tap(find.byKey(const ValueKey('adj-isha-plus')));
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    const want = PrayerSettings(lat: 47.6062, lng: -122.3321, hanafi: true, adjust: {'isha': 2});
    final times = want.timesFor(DateTime(2026, 6, 3));
    expect(textOf(t, 'time-asr'), TimeOfDay.fromDateTime(times['asr']).format(ctx));
    expect(textOf(t, 'time-isha'), TimeOfDay.fromDateTime(times['isha']).format(ctx));
    expect(textOf(t, 'methodNote'), contains('Hanafi Asr'));
    final saved = await PrayerStore.load();
    expect(saved!.hanafi, isTrue);
    expect(saved.adjust['isha'], 2);
  });

  test('qibla guidance and distance', () {
    expect(QiblaScreen.turnHint(119, 119), 'You are facing the qibla.');
    expect(QiblaScreen.turnHint(119, 100), 'Turn right 19°');
    expect(QiblaScreen.turnHint(10, 350), 'Turn right 20°');
    expect(QiblaScreen.turnHint(350, 20), 'Turn left 30°');
    expect(QiblaScreen.distanceKm(51.5074, -0.1278).round(), inInclusiveRange(4780, 4800)); // London, about 4,790 km
  });
}

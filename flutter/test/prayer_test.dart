// Prayer times against published timetables, the qibla against adhan's reference bearings, the Hijri date
// against the Umm al-Qura calendar the Companion web app shows, and the next/current prayer logic.
import 'dart:convert';
import 'dart:io';
import 'package:adhan/adhan.dart' as adhan;
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/prayer/prayer_calc.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

int minutesOf(String s) {
  final m = RegExp(r'(\d+):(\d+) ?(AM|PM|am|pm)').firstMatch(s)!;
  return (int.parse(m[1]!) % 12 + (m[3]!.toUpperCase() == 'PM' ? 12 : 0)) * 60 + int.parse(m[2]!);
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('every prayer time in the eight published reference timetables, to the minute', () {
    var checked = 0;
    final failures = <String>[];
    for (final f in Directory('test/fixtures/adhan').listSync().whereType<File>()) {
      final d = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      final p = d['params'] as Map<String, dynamic>;
      final m = methodById(p['method'] as String);
      expect(m.id, p['method'], reason: 'method ${p['method']} is offered');
      final params = m.calc.getParameters()
        ..madhab = p['madhab'] == 'Hanafi' ? adhan.Madhab.hanafi : adhan.Madhab.shafi
        ..highLatitudeRule = {
              'MiddleOfTheNight': adhan.HighLatitudeRule.middle_of_the_night,
              'SeventhOfTheNight': adhan.HighLatitudeRule.seventh_of_the_night,
              'TwilightAngle': adhan.HighLatitudeRule.twilight_angle,
            }[p['highLatitudeRule']] ??
            adhan.HighLatitudeRule.middle_of_the_night;
      final zone = tz.getLocation(p['timezone'] as String);
      final variance = (d['variance'] ?? 0) as int;
      for (final t in (d['times'] as List).cast<Map<String, dynamic>>()) {
        final ymd = (t['date'] as String).split('-').map(int.parse).toList();
        final pt = adhan.PrayerTimes(adhan.Coordinates((p['latitude'] as num).toDouble(), (p['longitude'] as num).toDouble()),
            adhan.DateComponents(ymd[0], ymd[1], ymd[2]), params);
        final got = {'fajr': pt.fajr, 'sunrise': pt.sunrise, 'dhuhr': pt.dhuhr, 'asr': pt.asr, 'maghrib': pt.maghrib, 'isha': pt.isha};
        got.forEach((name, instant) {
          checked++;
          final local = tz.TZDateTime.from(instant, zone);
          var diff = (local.hour * 60 + local.minute - minutesOf(t[name] as String)).abs();
          diff = diff < 1440 - diff ? diff : 1440 - diff;
          if (diff > variance) failures.add('${f.uri.pathSegments.last} ${t['date']} $name: got ${local.hour}:${local.minute}, expected ${t[name]}');
        });
      }
    }
    expect(failures, isEmpty, reason: failures.take(10).join('\n'));
    expect(checked, greaterThan(2700));
  });

  test("qibla bearings match adhan's reference values", () {
    for (final r in [[40.7128, -74.0059, 58], [-33.8688, 151.2093, 277], [33.7294, 73.0931, 256], [61.2181, -149.9003, 351], [51.5074, -0.1278, 119]]) {
      expect(qiblaBearing(r[0].toDouble(), r[1].toDouble()).round(), r[2], reason: '$r');
    }
  });

  test('Hijri dates are the Umm al-Qura calendar (as the Companion shows), 2024 to 2030', () {
    final ref = jsonDecode(File('test/fixtures/hijri-umalqura.json').readAsStringSync())['days'] as List;
    final wrong = <String>[];
    for (final r in ref) {
      final ymd = (r[0] as String).split('-').map(int.parse).toList();
      final h = hijriOf(DateTime(ymd[0], ymd[1], ymd[2]));
      if (h[0] != r[1] || h[1] != r[2] || h[2] != r[3]) wrong.add('${r[0]}: got $h, expected ${r.sublist(1)}');
    }
    expect(wrong, isEmpty, reason: wrong.take(10).join('\n'));
    expect(hijriText(DateTime(2025, 3, 1)), contains('Ramadan'));
    expect(hijriOf(DateTime(2024, 12, 2)), [1, 6, 1446]);
    expect(hijriOf(DateTime(2025, 3, 1), adjust: 1)[0], hijriOf(DateTime(2025, 3, 2))[0]);
  });

  test('method suggested for where you are', () {
    expect(suggestMethod(47.6062, -122.3321), 'NorthAmerica'); // Seattle
    expect(suggestMethod(51.5074, -0.1278), 'MoonsightingCommittee'); // London
    expect(suggestMethod(21.4225, 39.8262), 'UmmAlQura'); // Makkah
    expect(suggestMethod(25.2854, 51.531), 'Qatar');
    expect(suggestMethod(24.8607, 67.0011), 'Karachi');
    expect(suggestMethod(48.8566, 2.3522), 'MuslimWorldLeague'); // Paris
    expect(methods.length, 12);
  });

  test('next and current prayer, and the countdown text', () {
    const s = PrayerSettings(lat: 47.6062, lng: -122.3321);
    final day = DateTime(2026, 6, 1), t = s.timesFor(day);
    final before = upcoming(s, t['fajr'].subtract(const Duration(minutes: 5)));
    expect(before.next.key, 'fajr');
    expect(before.current, 'isha', reason: 'before Fajr it is still Isha');
    final morning = upcoming(s, t['sunrise'].add(const Duration(minutes: 5)));
    expect(morning.current, isNull);
    expect(morning.next.key, 'dhuhr');
    final evening = upcoming(s, t['isha'].add(const Duration(minutes: 5)));
    expect(evening.current, 'isha');
    expect(evening.next.key, 'fajr');
    expect(evening.nextAt.day, 2);
    expect(untilText(const Duration(minutes: 75)), 'in 1 h 15 min');
    expect(untilText(const Duration(minutes: 60)), 'in 1 h');
    expect(untilText(const Duration(seconds: 20)), 'in 1 min'); // as the Companion: rounded up
    expect(untilText(Duration.zero), 'in less than a minute');
    // adjustments and Hanafi Asr move the times
    final hanafi = const PrayerSettings(lat: 47.6062, lng: -122.3321, hanafi: true).timesFor(day);
    expect(hanafi['asr'].isAfter(t['asr']), isTrue);
    final adj = const PrayerSettings(lat: 47.6062, lng: -122.3321, adjust: {'isha': 5}).timesFor(day);
    expect(adj['isha'].difference(t['isha']).inMinutes, 5);
  });
}

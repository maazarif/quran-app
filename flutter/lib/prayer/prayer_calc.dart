import 'package:adhan/adhan.dart';
import 'umalqura_table.dart';

/// Prayer time calculation, worked out on the phone with the adhan library (the Dart port of the same library
/// the Companion web app uses). Tests check it against the published timetables adhan itself is tested against.

class Method {
  final String id, name, note;
  final CalculationMethod calc;
  const Method(this.id, this.name, this.note, this.calc);
}

const methods = [
  Method('MuslimWorldLeague', 'Muslim World League', 'Fajr 18°, Isha 17°. Widely used in Europe, the Far East and parts of the Americas.', CalculationMethod.muslim_world_league),
  Method('NorthAmerica', 'ISNA (North America)', 'Fajr 15°, Isha 15°. Used by many masjids in the US and Canada.', CalculationMethod.north_america),
  Method('MoonsightingCommittee', 'Moonsighting Committee', '18° with seasonal adjustments. Often recommended for North America and the UK.', CalculationMethod.moon_sighting_committee),
  Method('Egyptian', 'Egyptian General Authority', 'Fajr 19.5°, Isha 17.5°. Egypt, Syria, Lebanon, parts of Africa.', CalculationMethod.egyptian),
  Method('Karachi', 'Karachi (University of Islamic Sciences)', 'Fajr 18°, Isha 18°. Pakistan, India, Bangladesh, Afghanistan.', CalculationMethod.karachi),
  Method('UmmAlQura', 'Umm al-Qura, Makkah', 'Fajr 18.5°, Isha 90 minutes after Maghrib. Saudi Arabia. In Ramadan, add +30 to Isha.', CalculationMethod.umm_al_qura),
  Method('Dubai', 'Dubai', '18.2° with small offsets. United Arab Emirates.', CalculationMethod.dubai),
  Method('Qatar', 'Qatar', 'Fajr 18°, Isha 90 minutes after Maghrib.', CalculationMethod.qatar),
  Method('Kuwait', 'Kuwait', 'Fajr 18°, Isha 17.5°.', CalculationMethod.kuwait),
  Method('Singapore', 'Singapore, Malaysia, Indonesia', 'Fajr 20°, Isha 18°.', CalculationMethod.singapore),
  Method('Turkey', 'Diyanet (Turkey)', 'An approximation of the Diyanet method, less accurate outside Turkey.', CalculationMethod.turkey),
  Method('Tehran', 'Tehran (Institute of Geophysics)', 'Fajr 17.7°, Isha 14°, Maghrib 4.5°.', CalculationMethod.tehran),
];

Method methodById(String id) => methods.firstWhere((m) => m.id == id, orElse: () => methods.first);

// A sensible default for where you are (as in the Companion): [south, north, west, east, method], smaller areas first.
const _regions = [
  [24.4, 26.2, 50.7, 51.7, 'Qatar'], [28.5, 30.1, 46.5, 48.5, 'Kuwait'], [22.6, 26.1, 51.5, 56.4, 'Dubai'],
  [16.0, 32.2, 34.5, 55.7, 'UmmAlQura'], [22.0, 31.7, 25.0, 35.0, 'Egyptian'], [35.8, 42.2, 26.0, 44.8, 'Turkey'],
  [25.0, 39.8, 44.0, 63.3, 'Tehran'], [5.0, 37.1, 60.5, 92.7, 'Karachi'], [-11.0, 7.5, 95.0, 141.1, 'Singapore'],
  [49.8, 61.0, -11.0, 2.0, 'MoonsightingCommittee'], [14.5, 72.0, -170.0, -50.0, 'NorthAmerica'],
];

String suggestMethod(double lat, double lng) {
  for (final r in _regions) {
    if (lat >= (r[0] as double) && lat <= (r[1] as double) && lng >= (r[2] as double) && lng <= (r[3] as double)) {
      return r[4] as String;
    }
  }
  return 'MuslimWorldLeague';
}

/// The settings that decide the times.
class PrayerSettings {
  final double lat, lng;
  final String label;
  final String method; // '' = suggested for the location
  final bool hanafi;
  final String highLat; // 'auto', 'middle_of_the_night', 'seventh_of_the_night', 'twilight_angle'
  final Map<String, int> adjust; // minutes, per prayer
  final int hijriAdjust; // -2..2 days
  const PrayerSettings({
    required this.lat,
    required this.lng,
    this.label = 'My location',
    this.method = '',
    this.hanafi = false,
    this.highLat = 'auto',
    this.adjust = const {},
    this.hijriAdjust = 0,
  });

  String get activeMethod => method.isEmpty ? suggestMethod(lat, lng) : method;
  Coordinates get coords => Coordinates(lat, lng);

  CalculationParameters params() {
    final p = methodById(activeMethod).calc.getParameters();
    p.madhab = hanafi ? Madhab.hanafi : Madhab.shafi;
    p.highLatitudeRule = highLatitudeRule(highLat, lat);
    p.adjustments.fajr = adjust['fajr'] ?? 0;
    p.adjustments.sunrise = adjust['sunrise'] ?? 0;
    p.adjustments.dhuhr = adjust['dhuhr'] ?? 0;
    p.adjustments.asr = adjust['asr'] ?? 0;
    p.adjustments.maghrib = adjust['maghrib'] ?? 0;
    p.adjustments.isha = adjust['isha'] ?? 0;
    return p;
  }

  /// The six times of [day] (local calendar day), in the phone's time zone.
  DayTimes timesFor(DateTime day) => DayTimes.from(PrayerTimes(coords, DateComponents(day.year, day.month, day.day), params()));
}

/// adhan's recommendation (as adhan-js HighLatitudeRule.recommended): above 48° the seventh of the night.
HighLatitudeRule highLatitudeRule(String id, double lat) {
  switch (id) {
    case 'middle_of_the_night':
      return HighLatitudeRule.middle_of_the_night;
    case 'seventh_of_the_night':
      return HighLatitudeRule.seventh_of_the_night;
    case 'twilight_angle':
      return HighLatitudeRule.twilight_angle;
    default:
      return lat > 48 ? HighLatitudeRule.seventh_of_the_night : HighLatitudeRule.middle_of_the_night;
  }
}

class Prayer {
  final String key, en, ar;
  final bool minor;
  const Prayer(this.key, this.en, this.ar, {this.minor = false});
}

const prayers = [
  Prayer('fajr', 'Fajr', 'الفجر'),
  Prayer('sunrise', 'Sunrise', 'الشروق', minor: true),
  Prayer('dhuhr', 'Dhuhr', 'الظهر'),
  Prayer('asr', 'Asr', 'العصر'),
  Prayer('maghrib', 'Maghrib', 'المغرب'),
  Prayer('isha', 'Isha', 'العشاء'),
];

class DayTimes {
  final Map<String, DateTime> at;
  DayTimes(this.at);
  factory DayTimes.from(PrayerTimes t) => DayTimes({
        'fajr': t.fajr.toLocal(),
        'sunrise': t.sunrise.toLocal(),
        'dhuhr': t.dhuhr.toLocal(),
        'asr': t.asr.toLocal(),
        'maghrib': t.maghrib.toLocal(),
        'isha': t.isha.toLocal(),
      });
  DateTime operator [](String k) => at[k]!;
}

/// What comes next from [now], and which prayer's time it is.
class Upcoming {
  final String? current; // a prayer key, or null (after sunrise, before Dhuhr)
  final Prayer next;
  final DateTime nextAt;
  const Upcoming(this.current, this.next, this.nextAt);
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

Upcoming upcoming(PrayerSettings s, DateTime now) {
  final today = dayOf(now), t = s.timesFor(today);
  String? cur;
  Prayer? next;
  DateTime? nextAt;
  for (final p in prayers) {
    if (!t[p.key].isAfter(now)) {
      cur = p.minor ? null : p.key;
    } else if (next == null) {
      next = p;
      nextAt = t[p.key];
    }
  }
  if (next == null) {
    next = prayers.first;
    nextAt = s.timesFor(today.add(const Duration(days: 1)))['fajr'];
  }
  if (now.isBefore(t['fajr'])) cur = 'isha'; // before Fajr it is still last night's Isha
  return Upcoming(cur, next, nextAt!);
}

String untilText(Duration d) {
  final m = (d.inSeconds / 60).ceil().clamp(0, 1 << 30);
  if (m < 1) return 'in less than a minute';
  final h = m ~/ 60, r = m % 60;
  return 'in ${h > 0 ? '$h h ' : ''}${r > 0 || h == 0 ? '$r min' : ''}'.trim();
}

const hijriMonthsEn = ["Muharram", "Safar", "Rabi' al-Awwal", "Rabi' al-Thani", "Jumada al-Ula", "Jumada al-Akhirah",
  "Rajab", "Sha'ban", "Ramadan", "Shawwal", "Dhu al-Qa'dah", "Dhu al-Hijjah"];
const hijriMonthsAr = ["محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة"];

/// The Umm al-Qura date of [d] (with the ±2 day adjustment for local moonsighting): [day, month, year].
/// Same calendar as the Companion web app (see umalqura_table.dart); covers 1937 to 2077.
List<int> hijriOf(DateTime d, {int adjust = 0}) {
  final dn = DateTime.utc(d.year, d.month, d.day).add(Duration(days: adjust)).millisecondsSinceEpoch ~/ 86400000;
  final m = umalquraMonthStarts;
  if (dn < m.first || dn >= m.last + 30) throw RangeError('Hijri dates are available from 1937 to 2077');
  var lo = 0, hi = m.length - 1;
  while (lo < hi) {
    final mid = (lo + hi + 1) >> 1;
    if (m[mid] <= dn) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  final months = umalquraFirstMonth - 1 + lo;
  return [dn - m[lo] + 1, months % 12 + 1, umalquraFirstYear + months ~/ 12];
}

String hijriText(DateTime d, {int adjust = 0}) {
  final h = hijriOf(d, adjust: adjust);
  return '${h[0]} ${hijriMonthsEn[h[1] - 1]} ${h[2]} AH';
}

/// Qibla: bearing from true north, and the distance to the Kaaba in km.
double qiblaBearing(double lat, double lng) => Qibla(Coordinates(lat, lng)).direction;

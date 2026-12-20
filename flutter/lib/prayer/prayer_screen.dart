import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme.dart';
import 'prayer_calc.dart';

/// Where prayer settings are kept on the phone (never sent anywhere).
class PrayerStore {
  static const _key = 'prayer';
  static Future<PrayerSettings?> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return PrayerSettings(
      lat: (j['lat'] as num).toDouble(),
      lng: (j['lng'] as num).toDouble(),
      label: j['label'] as String? ?? 'My location',
      method: j['method'] as String? ?? '',
      hanafi: j['hanafi'] as bool? ?? false,
      highLat: j['highLat'] as String? ?? 'auto',
      adjust: (j['adjust'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, (v as num).toInt())),
      hijriAdjust: (j['hijriAdjust'] as num?)?.toInt() ?? 0,
    );
  }

  static Future<void> save(PrayerSettings s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode({
      'lat': s.lat, 'lng': s.lng, 'label': s.label, 'method': s.method, 'hanafi': s.hanafi,
      'highLat': s.highLat, 'adjust': s.adjust, 'hijriAdjust': s.hijriAdjust,
    }));
  }
}

PrayerSettings copyWith(PrayerSettings s,
        {double? lat, double? lng, String? label, String? method, bool? hanafi, String? highLat, Map<String, int>? adjust, int? hijriAdjust}) =>
    PrayerSettings(
      lat: lat ?? s.lat,
      lng: lng ?? s.lng,
      label: label ?? s.label,
      method: method ?? s.method,
      hanafi: hanafi ?? s.hanafi,
      highLat: highLat ?? s.highLat,
      adjust: adjust ?? s.adjust,
      hijriAdjust: hijriAdjust ?? s.hijriAdjust,
    );

class PrayerScreen extends StatefulWidget {
  final DateTime Function() clock; // tests set the time
  const PrayerScreen({super.key, this.clock = DateTime.now});
  @override
  State<PrayerScreen> createState() => PrayerScreenState();
}

class PrayerScreenState extends State<PrayerScreen> {
  PrayerSettings? settings;
  bool loaded = false;
  int dayOffset = 0;
  Timer? _tick;
  String? error;

  @override
  void initState() {
    super.initState();
    PrayerStore.load().then((s) => setState(() {
          settings = s;
          loaded = true;
        }));
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> update(PrayerSettings s) async {
    setState(() => settings = s);
    await PrayerStore.save(s);
  }

  Future<void> useGps() async {
    setState(() => error = null);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        setState(() => error = 'Location permission is off. Allow it in Settings, or enter your location yourself.');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)));
      double r(double x) => (x * 1e4).round() / 1e4;
      final s = settings;
      await update(s == null
          ? PrayerSettings(lat: r(pos.latitude), lng: r(pos.longitude))
          : copyWith(s, lat: r(pos.latitude), lng: r(pos.longitude), label: 'My location'));
    } catch (e) {
      setState(() => error = "Couldn't get your location just now. Try again, or enter it yourself.");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const Center(child: CircularProgressIndicator());
    final s = settings;
    if (s == null) return _whereAreYou();
    final now = widget.clock();
    final day = dayOf(now).add(Duration(days: dayOffset));
    final t = s.timesFor(day);
    final up = upcoming(s, now);
    final pal = context.pal;
    final m = methodById(s.activeMethod);
    String fmt(DateTime d) => TimeOfDay.fromDateTime(d).format(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Prayer times', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          Text(s.label, style: TextStyle(fontSize: 12.5, color: pal.muted)),
        ]),
        actions: [
          IconButton(key: const ValueKey('qibla'), tooltip: 'Qibla', icon: const Icon(Icons.explore_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => QiblaScreen(settings: s)))),
          IconButton(key: const ValueKey('month'), tooltip: 'This month', icon: const Icon(Icons.calendar_month_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MonthScreen(settings: s, month: day)))),
          IconButton(key: const ValueKey('prayerSettings'), tooltip: 'Prayer settings', icon: const Icon(Icons.tune),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PrayerSettingsScreen(screen: this)))),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        // next prayer
        Container(
          key: const ValueKey('next'),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: pal.frame, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Next prayer', style: TextStyle(color: pal.paper.withValues(alpha: .8), fontSize: 13)),
            const SizedBox(height: 2),
            Row(children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Text(_label(up.next, up.nextAt).$1, style: TextStyle(color: pal.paper, fontSize: 28, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 10),
                    Text(fmt(up.nextAt), key: const ValueKey('nextAt'), style: TextStyle(color: pal.paper, fontSize: 22)),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              Text(up.next.ar, style: TextStyle(fontFamily: Fonts.arabicUi, color: pal.gilt, fontSize: 24)),
            ]),
            Text(untilText(up.nextAt.difference(now)), key: const ValueKey('until'), style: TextStyle(color: pal.paper, fontSize: 15)),
          ]),
        ),
        const SizedBox(height: 14),
        // the day
        Row(children: [
          IconButton(key: const ValueKey('prevDay'), onPressed: () => setState(() => dayOffset--), icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: Column(children: [
              Text(dayOffset == 0 ? 'Today' : MaterialLocalizations.of(context).formatFullDate(day),
                  key: const ValueKey('dayName'), style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(hijriText(day, adjust: s.hijriAdjust), key: const ValueKey('hijri'), style: TextStyle(color: pal.muted, fontSize: 13)),
            ]),
          ),
          IconButton(key: const ValueKey('nextDay'), onPressed: () => setState(() => dayOffset++), icon: const Icon(Icons.chevron_right)),
        ]),
        Container(
          decoration: BoxDecoration(color: pal.paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: pal.line)),
          child: Column(children: [
            for (final p in prayers)
              Container(
                key: ValueKey('row-${p.key}'),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: dayOffset == 0 && up.current == p.key ? pal.cur : null,
                  border: p == prayers.first ? null : Border(top: BorderSide(color: pal.line)),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_label(p, day).$1,
                          style: TextStyle(fontWeight: p.minor ? FontWeight.w400 : FontWeight.w600, color: p.minor ? pal.muted : pal.ink, fontSize: 16)),
                      if (_label(p, day).$2 != null) Text(_label(p, day).$2!, style: TextStyle(fontSize: 12, color: pal.muted)),
                    ]),
                  ),
                  Text(p.ar, style: TextStyle(fontFamily: Fonts.arabicUi, color: pal.muted, fontSize: 17)),
                  const SizedBox(width: 12),
                  SizedBox(
                      width: 86,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(fmt(t[p.key]), key: ValueKey('time-${p.key}'), textAlign: TextAlign.right,
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: p.minor ? pal.muted : pal.ink, fontFeatures: const [FontFeature.tabularFigures()])),
                      )),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        Text('${m.name}${s.hanafi ? ' · Hanafi Asr' : ''}${s.method.isEmpty ? ' (suggested for your area)' : ''}',
            key: const ValueKey('methodNote'), textAlign: TextAlign.center, style: TextStyle(color: pal.muted, fontSize: 12.5)),
        Text('Calculated on your phone. Check against your masjid and adjust in prayer settings if needed.',
            textAlign: TextAlign.center, style: TextStyle(color: pal.muted, fontSize: 12.5)),
      ]),
    );
  }

  /// Friday's Dhuhr is Jumu'ah.
  (String, String?) _label(Prayer p, DateTime day) =>
      p.key == 'dhuhr' && day.weekday == DateTime.friday ? ("Jumu'ah", 'Dhuhr time') : (p.en, null);

  Widget _whereAreYou() {
    final pal = context.pal;
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('بِسْمِ اللَّهِ', style: TextStyle(fontFamily: Fonts.arabicUi, fontSize: 28, color: pal.frame)),
            const SizedBox(height: 8),
            const Text('Where are you?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Prayer times are worked out for your exact location. Your location stays on this phone.', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(key: const ValueKey('useGps'), onPressed: useGps, icon: const Icon(Icons.my_location), label: const Text('Use my location')),
            TextButton(key: const ValueKey('enterLoc'), onPressed: () => enterLocation(context, this), child: const Text('Enter it myself')),
            if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red))),
          ]),
        ),
      ),
    );
  }
}

/// Type in a place by its coordinates (press and hold a place in a maps app to copy them).
Future<void> enterLocation(BuildContext context, PrayerScreenState screen) async {
  final name = TextEditingController(text: screen.settings?.label ?? '');
  final coords = TextEditingController(text: screen.settings == null ? '' : '${screen.settings!.lat}, ${screen.settings!.lng}');
  String? err;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(builder: (context, set) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Your location', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const Text('Paste the coordinates of your town: press and hold a place in your maps app to copy them.', style: TextStyle(fontSize: 13)),
          TextField(key: const ValueKey('locName'), controller: name, decoration: const InputDecoration(labelText: 'Name (for example, Seattle)')),
          TextField(key: const ValueKey('locCoords'), controller: coords, decoration: InputDecoration(labelText: 'Latitude, longitude', errorText: err)),
          const SizedBox(height: 14),
          FilledButton(
            key: const ValueKey('locSave'),
            onPressed: () {
              final parts = coords.text.split(RegExp(r'[,\s]+')).where((x) => x.isNotEmpty).map(double.tryParse).toList();
              if (parts.length != 2 || parts.contains(null) || parts[0]!.abs() > 90 || parts[1]!.abs() > 180) {
                set(() => err = 'Enter two numbers, like 47.6062, -122.3321');
                return;
              }
              final label = name.text.trim().isEmpty ? 'My location' : name.text.trim();
              final s = screen.settings;
              screen.update(s == null
                  ? PrayerSettings(lat: parts[0]!, lng: parts[1]!, label: label)
                  : copyWith(s, lat: parts[0]!, lng: parts[1]!, label: label));
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ]),
      );
    }),
  );
}

class MonthScreen extends StatelessWidget {
  final PrayerSettings settings;
  final DateTime month;
  const MonthScreen({super.key, required this.settings, required this.month});
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final first = DateTime(month.year, month.month, 1);
    final days = DateTime(month.year, month.month + 1, 0).day;
    String fmt(DateTime d) => TimeOfDay.fromDateTime(d).format(context).replaceAll(' AM', '').replaceAll(' PM', '');
    return Scaffold(
      appBar: AppBar(title: Text(MaterialLocalizations.of(context).formatMonthYear(first))),
      body: ListView(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Table(
            columnWidths: const {0: FixedColumnWidth(44)},
            children: [
              TableRow(children: [for (final h in ['', 'Fajr', 'Sun', 'Dhuhr', 'Asr', 'Mgrb', 'Isha']) _cell(h, pal, bold: true)]),
              for (var i = 0; i < days; i++)
                () {
                  final d = first.add(Duration(days: i)), t = settings.timesFor(d);
                  final today = dayOf(DateTime.now()) == dayOf(d);
                  return TableRow(
                    decoration: BoxDecoration(color: today ? pal.cur : null),
                    children: [_cell('${d.day}', pal, bold: true), for (final p in prayers) _cell(fmt(t[p.key]), pal)],
                  );
                }(),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _cell(String s, Palette pal, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Text(s, textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, fontFeatures: const [FontFeature.tabularFigures()])),
      );
}

class PrayerSettingsScreen extends StatefulWidget {
  final PrayerScreenState screen;
  const PrayerSettingsScreen({super.key, required this.screen});
  @override
  State<PrayerSettingsScreen> createState() => _PrayerSettingsScreenState();
}

class _PrayerSettingsScreenState extends State<PrayerSettingsScreen> {
  PrayerSettings get s => widget.screen.settings!;
  Future<void> set(PrayerSettings n) async {
    await widget.screen.update(n);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final suggested = methodById(suggestMethod(s.lat, s.lng)).name;
    return Scaffold(
      appBar: AppBar(title: const Text('Prayer settings')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Location'),
          subtitle: Text('${s.label} · ${s.lat}, ${s.lng}'),
          trailing: Wrap(children: [
            IconButton(tooltip: 'Use my location', icon: const Icon(Icons.my_location), onPressed: () async {
              await widget.screen.useGps();
              setState(() {});
            }),
            IconButton(tooltip: 'Enter it', icon: const Icon(Icons.edit_location_alt_outlined), onPressed: () async {
              await enterLocation(context, widget.screen);
              setState(() {});
            }),
          ]),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          key: const ValueKey('methodSel'),
          initialValue: s.method,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Calculation method'),
          items: [
            DropdownMenuItem(value: '', child: Text('Suggested: $suggested')),
            for (final m in methods) DropdownMenuItem(value: m.id, child: Text(m.name)),
          ],
          onChanged: (v) => set(copyWith(s, method: v)),
        ),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(methodById(s.activeMethod).note, style: const TextStyle(fontSize: 12.5))),
        const SizedBox(height: 16),
        const Text('Asr time', style: TextStyle(fontWeight: FontWeight.w600)),
        SegmentedButton<bool>(
          key: const ValueKey('asrSel'),
          segments: const [ButtonSegment(value: false, label: Text('Standard')), ButtonSegment(value: true, label: Text('Hanafi'))],
          selected: {s.hanafi},
          onSelectionChanged: (v) => set(copyWith(s, hanafi: v.first)),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: s.highLat,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'High-latitude rule (far north or south)'),
          items: const [
            DropdownMenuItem(value: 'auto', child: Text('Automatic')),
            DropdownMenuItem(value: 'middle_of_the_night', child: Text('Middle of the night')),
            DropdownMenuItem(value: 'seventh_of_the_night', child: Text('Seventh of the night')),
            DropdownMenuItem(value: 'twilight_angle', child: Text('Twilight angle')),
          ],
          onChanged: (v) => set(copyWith(s, highLat: v)),
        ),
        const SizedBox(height: 16),
        const Text('Adjust each time to match your masjid (minutes)', style: TextStyle(fontWeight: FontWeight.w600)),
        for (final p in prayers)
          Row(children: [
            Expanded(child: Text(p.en)),
            IconButton(key: ValueKey('adj-${p.key}-minus'), icon: const Icon(Icons.remove), onPressed: () => _adj(p.key, -1)),
            SizedBox(width: 36, child: Text('${s.adjust[p.key] ?? 0}', textAlign: TextAlign.center)),
            IconButton(key: ValueKey('adj-${p.key}-plus'), icon: const Icon(Icons.add), onPressed: () => _adj(p.key, 1)),
          ]),
        const SizedBox(height: 16),
        const Text('Hijri date (local moonsighting)', style: TextStyle(fontWeight: FontWeight.w600)),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: -2, label: Text('−2')), ButtonSegment(value: -1, label: Text('−1')), ButtonSegment(value: 0, label: Text('0')),
            ButtonSegment(value: 1, label: Text('+1')), ButtonSegment(value: 2, label: Text('+2')),
          ],
          selected: {s.hijriAdjust},
          onSelectionChanged: (v) => set(copyWith(s, hijriAdjust: v.first)),
        ),
      ]),
    );
  }

  void _adj(String k, int by) {
    final a = Map<String, int>.from(s.adjust);
    a[k] = ((a[k] ?? 0) + by).clamp(-60, 60);
    set(copyWith(s, adjust: a));
  }
}

/// Qibla: the bearing, the distance, and a live compass on phones that have one.
class QiblaScreen extends StatelessWidget {
  final PrayerSettings settings;
  const QiblaScreen({super.key, required this.settings});

  static double distanceKm(double lat, double lng) {
    const r = 6371.0, klat = 21.4225, klng = 39.8262;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(klat - lat), dLng = rad(klng - lng);
    final a = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat)) * math.cos(rad(klat)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(a));
  }

  static String turnHint(double bearing, double heading) {
    final diff = ((bearing - heading + 540) % 360) - 180; // -180..180, + means turn right
    if (diff.abs() <= 4) return 'You are facing the qibla.';
    return 'Turn ${diff > 0 ? 'right' : 'left'} ${diff.abs().round()}°';
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final bearing = qiblaBearing(settings.lat, settings.lng);
    final km = distanceKm(settings.lat, settings.lng).round();
    return Scaffold(
      appBar: AppBar(title: const Text('Qibla')),
      body: StreamBuilder<CompassEvent>(
        stream: FlutterCompass.events,
        builder: (context, snap) {
          final heading = snap.data?.heading;
          return ListView(padding: const EdgeInsets.all(24), children: [
            Text('${bearing.round()}°', key: const ValueKey('bearing'), textAlign: TextAlign.center,
                style: TextStyle(fontSize: 48, fontWeight: FontWeight.w700, color: pal.frame)),
            const Text('clockwise from true north', textAlign: TextAlign.center),
            const SizedBox(height: 20),
            SizedBox(
              height: 260,
              child: Transform.rotate(
                angle: -(heading ?? 0) * math.pi / 180,
                child: CustomPaint(painter: _Dial(pal, bearing)),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              heading == null
                  ? 'Hold your phone flat. If no compass shows, face ${bearing.round()}° clockwise from north.'
                  : turnHint(bearing, heading),
              key: const ValueKey('qHint'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Text('$km km to the Kaaba · ${settings.label}', textAlign: TextAlign.center, style: TextStyle(color: pal.muted)),
          ]);
        },
      ),
    );
  }
}

class _Dial extends CustomPainter {
  final Palette pal;
  final double bearing;
  _Dial(this.pal, this.bearing);
  @override
  void paint(Canvas c, Size size) {
    final o = size.center(Offset.zero), r = math.min(size.width, size.height) / 2 - 8;
    c.drawCircle(o, r, Paint()..color = pal.paper);
    c.drawCircle(o, r, Paint()..color = pal.frame..style = PaintingStyle.stroke..strokeWidth = 2);
    final tp = TextPainter(text: TextSpan(text: 'N', style: TextStyle(color: pal.frame, fontWeight: FontWeight.w700, fontSize: 16)), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, o + Offset(-tp.width / 2, -r + 6));
    final a = (bearing - 90) * math.pi / 180;
    final tip = o + Offset(math.cos(a), math.sin(a)) * (r - 24);
    c.drawLine(o, tip, Paint()..color = pal.gilt..strokeWidth = 4..strokeCap = StrokeCap.round);
    c.drawRect(Rect.fromCenter(center: tip, width: 18, height: 18), Paint()..color = pal.ink);
  }

  @override
  bool shouldRepaint(_Dial old) => old.bearing != bearing;
}

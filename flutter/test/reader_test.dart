// The Mushaf pages as drawn on screen: every ayah's text exactly as stored, navigation, marking your place, zoom.
import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/main.dart';
import 'package:noor/quran/meta.dart';
import 'package:noor/quran/mushaf_page.dart';
import 'package:noor/quran/quran_data.dart';
import 'package:noor/quran/reader_screen.dart';
import 'package:noor/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

late QuranData d;

/// The ayah text spans drawn on screen, in order: [key, text].
List<List<String>> ayahSpans(WidgetTester t) {
  final out = <List<String>>[];
  for (final rt in t.widgetList<RichText>(find.byType(RichText))) {
    rt.text.visitChildren((s) {
      if (s is AyahSpan && s.isAyahText) out.add([s.ayahKey, s.text!]);
      return true;
    });
  }
  return out;
}

AyahSpan spanOf(WidgetTester t, String k) {
  AyahSpan? found;
  for (final rt in t.widgetList<RichText>(find.byType(RichText))) {
    rt.text.visitChildren((s) {
      if (s is AyahSpan && s.isAyahText && s.ayahKey == k) found = s;
      return found == null;
    });
  }
  return found!;
}

Widget wrap(Widget child) => MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: SingleChildScrollView(child: child)));

Future<void> openApp(WidgetTester t) async {
  t.view.physicalSize = const Size(390 * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(NoorApp(quran: Future.value(d)));
  await t.pumpAndSettle();
}

String where(WidgetTester t) => t.widget<Text>(find.byKey(const ValueKey('where'))).data!;

void main() {
  setUpAll(() {
    d = QuranData.parse(File('assets/data/uthmani-hafs.json').readAsStringSync(),
        File('assets/data/madani-pages.json').readAsStringSync());
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('every one of the 604 pages draws its ayat exactly as stored, each ayah once', (t) async {
    final seen = <String>{};
    for (var p = 1; p <= 604; p++) {
      await t.pumpWidget(wrap(MushafPage(data: d, page: p)));
      final spans = ayahSpans(t);
      expect(spans.map((x) => x[0]).toList(), d.pages[p].map((r) => r.key).toList(), reason: 'page $p');
      for (final x in spans) {
        final r = AyahRef.parse(x[0]);
        expect(x[1], d.text(r.s, r.a), reason: 'ayah ${x[0]} on page $p');
        expect(seen.add(x[0]), isTrue);
      }
      expect(t.widget<Text>(find.byKey(const ValueKey('folio'))).data, arabicNumber(p));
    }
    expect(seen.length, 6236);
  });

  testWidgets('surah titles and the Basmala line (the source\'s own 1:1), none before At-Tawbah or in Al-Fatihah', (t) async {
    await t.pumpWidget(wrap(MushafPage(data: d, page: 2)));
    expect(find.byKey(const ValueKey('surah-2')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const ValueKey('basmala-2'))).data, d.basmala);
    await t.pumpWidget(wrap(MushafPage(data: d, page: 1)));
    expect(find.byKey(const ValueKey('basmala-1')), findsNothing);
    await t.pumpWidget(wrap(MushafPage(data: d, page: d.ayahPage['9:1']!)));
    expect(find.byKey(const ValueKey('surah-9')), findsOneWidget);
    expect(find.byKey(const ValueKey('basmala-9')), findsNothing);
    // a page where two surahs begin (An-Nas and Al-Falaq on page 604)
    await t.pumpWidget(wrap(MushafPage(data: d, page: 604)));
    for (final s in [112, 113, 114]) {
      expect(find.byKey(ValueKey('surah-$s')), findsOneWidget);
      expect(t.widget<Text>(find.byKey(ValueKey('basmala-$s'))).data, d.basmala);
    }
    expect(surahAr[113], 'الناس');
  });

  testWidgets('the app opens on page 1; Next and Previous turn the page; the page is kept after a restart', (t) async {
    await openApp(t);
    expect(where(t), startsWith('Page 1 of 604'));
    expect(ayahSpans(t).first, ['1:1', d.text(1, 1)]);
    await t.tap(find.byKey(const ValueKey('next')));
    await t.pumpAndSettle();
    expect(where(t), startsWith('Page 2 of 604'));
    await t.tap(find.byKey(const ValueKey('next')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('prev')));
    await t.pumpAndSettle();
    expect(where(t), startsWith('Page 2 of 604'));
    // a fresh start opens where you were
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(NoorApp(quran: Future.value(d)));
    await t.pumpAndSettle();
    expect(where(t), startsWith('Page 2 of 604'));
  });

  testWidgets('swiping right turns to the next page (the Mushaf reads right to left)', (t) async {
    await openApp(t);
    await t.drag(find.byKey(const ValueKey('pages')), const Offset(300, 0));
    await t.pumpAndSettle();
    expect(where(t), startsWith('Page 2 of 604'));
    await t.drag(find.byKey(const ValueKey('pages')), const Offset(-300, 0));
    await t.pumpAndSettle();
    expect(where(t), startsWith('Page 1 of 604'));
  });

  testWidgets('Go to: a surah, a juz or a page number opens that page', (t) async {
    await openApp(t);
    await t.tap(find.byKey(const ValueKey('jump')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const ValueKey('surah-item-36')), 400, scrollable: find.byType(Scrollable).last);
    await t.tap(find.byKey(const ValueKey('surah-item-36')));
    await t.pumpAndSettle();
    expect(where(t), startsWith('Page 440 of 604'));
    await t.tap(find.byKey(const ValueKey('jump')));
    await t.pumpAndSettle();
    await t.tap(find.text('Juz'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('juz-item-2')));
    await t.pumpAndSettle();
    expect(where(t), startsWith('Page 22 of 604'));
    await t.tap(find.byKey(const ValueKey('jump')));
    await t.pumpAndSettle();
    await t.tap(find.text('Page').last);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('pageField')), '604');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(where(t), startsWith('Page 604 of 604'));
    expect(ayahSpans(t).last, ['114:6', d.text(114, 6)]);
  });

  testWidgets('tapping an ayah marks your place (one at a time), and it is kept after a restart', (t) async {
    await openApp(t);
    (spanOf(t, '1:3').recognizer as AyahGesture).onTap!();
    await t.pump();
    expect(spanOf(t, '1:3').style!.backgroundColor, Palette.light.cur);
    (spanOf(t, '1:5').recognizer as AyahGesture).onTap!();
    await t.pump();
    expect(spanOf(t, '1:3').style!.backgroundColor, isNull);
    expect(spanOf(t, '1:5').style!.backgroundColor, Palette.light.cur);
    expect(spanOf(t, '1:5').text, d.text(1, 5), reason: 'marking never changes the text');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(NoorApp(quran: Future.value(d)));
    await t.pumpAndSettle();
    expect(spanOf(t, '1:5').style!.backgroundColor, Palette.light.cur);
  });

  Future<void> pinch(WidgetTester t, Offset c, double from, double to) async {
    final a = await t.startGesture(c - Offset(from / 2, 0), pointer: 1);
    final b = await t.startGesture(c + Offset(from / 2, 0), pointer: 2);
    for (var i = 1; i <= 10; i++) {
      final dd = from + (to - from) * i / 10;
      await a.moveTo(c - Offset(dd / 2, 0));
      await b.moveTo(c + Offset(dd / 2, 0));
      await t.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await b.up();
    await t.pumpAndSettle();
  }

  testWidgets('zoom: two fingers magnify the page itself; the text size and the lines stay as they were', (t) async {
    await openApp(t);
    await t.tap(find.byKey(const ValueKey('next')));
    await t.pumpAndSettle();
    final st = t.state<ReaderScreenState>(find.byType(ReaderScreen));
    final size0 = st.fontSize;
    final pageBox = t.getSize(find.byKey(const ValueKey('page-2')));
    await pinch(t, const Offset(195, 400), 40, 300);
    expect(st.zoom, greaterThan(3));
    expect(find.byKey(const ValueKey('zoomReset')), findsOneWidget);
    expect(find.textContaining('% · Reset'), findsOneWidget);
    expect(st.fontSize, size0, reason: 'the text size setting is untouched');
    expect(t.getSize(find.byKey(const ValueKey('page-2'))), pageBox, reason: 'not laid out again');
    final sp = await SharedPreferences.getInstance();
    expect(sp.getDouble('fontSize'), isNull);
    // while zoomed, a swipe moves around the page instead of turning it
    await t.drag(find.byKey(const ValueKey('pages')), const Offset(300, 0));
    await t.pumpAndSettle();
    expect(where(t), startsWith('Page 2 of 604'));
    // the next page keeps the zoom
    await t.tap(find.byKey(const ValueKey('next')));
    await t.pumpAndSettle();
    expect(where(t), startsWith('Page 3 of 604'));
    expect(st.zoom, greaterThan(3));
    // reset
    await t.tap(find.byKey(const ValueKey('zoomReset')));
    await t.pumpAndSettle();
    expect(st.zoom, 1);
    expect(find.byKey(const ValueKey('zoomReset')), findsNothing);
  });

  testWidgets('zoom goes as far as 40x, enough for one word to fill the screen', (t) async {
    await openApp(t);
    final st = t.state<ReaderScreenState>(find.byType(ReaderScreen));
    for (var i = 0; i < 4; i++) {
      await pinch(t, const Offset(195, 400), 40, 300);
    }
    expect(st.zoom, closeTo(maxZoom, .01));
  });

  testWidgets('the text size setting lays the page out larger; zoom is separate', (t) async {
    await openApp(t);
    await t.tap(find.byTooltip('Text size'));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const ValueKey('fontSize')), const Offset(200, 0));
    await t.pumpAndSettle();
    final st = t.state<ReaderScreenState>(find.byType(ReaderScreen));
    expect(st.fontSize, greaterThan(26));
    expect(st.zoom, 1);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getDouble('fontSize'), st.fontSize);
    expect(GestureBinding.instance, isNotNull);
  });
}

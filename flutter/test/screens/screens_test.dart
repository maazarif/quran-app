// Pictures of the app as it draws, with the real fonts, for checking by eye. Run with --update-goldens to write
// them (CI does, and keeps them on the flutter-screens branch); they are not compared, so they never fail a build.
@Tags(['screens'])
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/main.dart';
import 'package:noor/quran/quran_data.dart';
import 'package:noor/quran/reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadFont(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  late QuranData d;
  setUpAll(() async {
    d = QuranData.parse(File('assets/data/uthmani-hafs.json').readAsStringSync(),
        File('assets/data/madani-pages.json').readAsStringSync());
    await loadFont('Amiri Quran', ['assets/fonts/amiri-quran.ttf']);
    await loadFont('Amiri', ['assets/fonts/amiri-regular.ttf', 'assets/fonts/amiri-bold.ttf']);
    await loadFont('Figtree', ['assets/fonts/figtree.ttf']);
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root != null) await loadFont('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });

  Future<void> shot(WidgetTester t, String name, {int page = 1, Brightness b = Brightness.light, Future<void> Function()? then}) async {
    SharedPreferences.setMockInitialValues({'page': page});
    t.view.physicalSize = const Size(390 * 2, 844 * 2);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.platformBrightnessTestValue = b;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await t.pumpWidget(NoorApp(quran: Future.value(d)));
    await t.pumpAndSettle();
    if (then != null) await then();
    await expectLater(find.byType(NoorApp), matchesGoldenFile('out/$name.png'));
  }

  testWidgets('page 1', (t) => shot(t, 'page-001'));
  testWidgets('page 2', (t) => shot(t, 'page-002', page: 2));
  testWidgets('page 50', (t) => shot(t, 'page-050', page: 50));
  testWidgets('page 604', (t) => shot(t, 'page-604', page: 604));
  testWidgets('page 50 dark', (t) => shot(t, 'page-050-dark', page: 50, b: Brightness.dark));
  testWidgets('page 50 zoomed 4x', (t) => shot(t, 'page-050-zoom', page: 50, then: () async {
        final a = await t.startGesture(const Offset(180, 420), pointer: 1);
        final b = await t.startGesture(const Offset(210, 420), pointer: 2);
        for (var i = 1; i <= 10; i++) {
          await a.moveTo(Offset(180 - 12.0 * i, 420));
          await b.moveTo(Offset(210 + 12.0 * i, 420));
          await t.pump(const Duration(milliseconds: 16));
        }
        await a.up();
        await b.up();
        await t.pumpAndSettle();
        expect(t.state<ReaderScreenState>(find.byType(ReaderScreen)).zoom, greaterThan(3));
      }));
}

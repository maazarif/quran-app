# Noor (Flutter)

The Mushaf Reader and the Muslim Companion as one native app for Android and iPhone, built with Flutter 3.38.5.
Everything is built and tested on GitHub (`.github/workflows/flutter.yml`); the latest Android test build is on the
[noor-android-latest](https://github.com/maazarif/quran-app/releases/tag/noor-android-latest) release.

## Done
- **Quran (Madani):** the 604 pages, drawn from the same verified Uthmani file as the web app (byte-identical,
  checked by checksum); a test draws all 604 pages and compares every ayah with the file. Page turns right to left,
  Go to surah / juz / page, your place marked by a tap and kept, text size, and pinch zoom up to 40x (the page itself
  is magnified; nothing is laid out again).
- **Prayer:** times calculated on the phone with adhan (Dart), checked against eight published timetables (2,700+
  times to the minute); next prayer with a countdown, current prayer, Jumu'ah, other days, the month; the 12 methods
  with one suggested for your area, Hanafi Asr, high-latitude rule, minute adjustments; Hijri date from the same
  Umm al-Qura calendar as the Companion (`lib/prayer/umalqura_table.dart`, generated from ICU) with ±2 days; qibla
  bearing and distance with a live compass.
- **Athkar, duas, hadith:** the Companion's files unchanged (checksums checked): morning and evening athkar with
  counters kept for the day, after-prayer, sleep and waking athkar; 11 categories of Hisn al-Muslim with search;
  the 99 Names; hadith of the day, the two forty-hadith books, and the seven collections a chapter at a time
  (downloaded from a pinned commit, then kept on the phone).

## Still to come
Prayer notifications · IndoPak edition · translations, bookmarks, highlights · recitation with native background
audio, CarPlay and Android Auto · giving (zakat) · Home Screen widgets · signed store builds.

## Files
- `lib/quran/` Mushaf pages, `lib/prayer/` prayer times and qibla, `lib/companion/` athkar, duas, hadith.
- `assets/data/` the bundled text (copied unchanged; tests compare them with the originals), `assets/fonts/` the web
  app's fonts unpacked from WOFF to TTF (`tool/convert_fonts.py`), `assets/data/madani-pages.json` the page of each
  ayah from quran-meta 6.0.17 (`tool/make_page_map.mjs`).
- `test/` unit and widget tests; `test/screens/` takes pictures of the screens (kept on the `flutter-screens` branch).

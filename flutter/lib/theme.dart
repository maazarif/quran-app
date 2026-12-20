import 'package:flutter/material.dart';

/// The app's colours: the same green, gilt and paper as the web app, in a light and a dark version.
@immutable
class Palette extends ThemeExtension<Palette> {
  final Color ground, paper, ink, muted, frame, gilt, line, chip, cur, play;
  const Palette({
    required this.ground,
    required this.paper,
    required this.ink,
    required this.muted,
    required this.frame,
    required this.gilt,
    required this.line,
    required this.chip,
    required this.cur,
    required this.play,
  });

  static const light = Palette(
    ground: Color(0xFFE3E8E2),
    paper: Color(0xFFFBF8EE),
    ink: Color(0xFF1D2421),
    muted: Color(0xFF5F6D66),
    frame: Color(0xFF1F5A4B),
    gilt: Color(0xFFA8833A),
    line: Color(0xFFCFD8D0),
    chip: Color(0xFFEEF2EC),
    cur: Color(0x2B1F5A4B),
    play: Color(0x38A8833A),
  );
  static const dark = Palette(
    ground: Color(0xFF0C1311),
    paper: Color(0xFF161F1C),
    ink: Color(0xFFEBE4CF),
    muted: Color(0xFF9AA89F),
    frame: Color(0xFF4F9A83),
    gilt: Color(0xFFCFAE62),
    line: Color(0xFF2A3632),
    chip: Color(0xFF1E2A26),
    cur: Color(0x3D78C8AA),
    play: Color(0x38CFAE62),
  );

  @override
  Palette copyWith() => this;
  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) => (other is Palette && t > .5) ? other : this;
}

extension PaletteOf on BuildContext {
  Palette get pal => Theme.of(this).extension<Palette>()!;
}

ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.light ? Palette.light : Palette.dark;
  final scheme = ColorScheme.fromSeed(seedColor: p.frame, brightness: b, surface: p.paper, primary: p.frame);
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.ground,
    fontFamily: 'Figtree',
    extensions: [p],
    appBarTheme: AppBarTheme(backgroundColor: p.ground, foregroundColor: p.ink, elevation: 0, scrolledUnderElevation: 0),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: p.paper, indicatorColor: p.chip),
  );
}

/// Font family names, as declared in pubspec.yaml.
class Fonts {
  static const quran = 'Amiri Quran';
  static const arabicUi = 'Amiri';
}

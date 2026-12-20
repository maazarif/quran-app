import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'meta.dart';
import 'quran_data.dart';

/// One page of the Madani Mushaf: a framed page with its running head, surah titles, Basmala lines, the ayat as
/// one justified right-to-left paragraph per surah, and the page number.
///
/// Every ayah is drawn from [QuranData.text] exactly as stored, followed by its number in an ornament ﴿١﴾. The
/// ayah's own text is always one text span on its own (tests read these spans back and compare them with the file).
class MushafPage extends StatefulWidget {
  final QuranData data;
  final int page;
  final double fontSize;
  final String? current; // the ayah marking your place ("2:255")
  final String? playing;
  final Map<String, Color> highlights;
  final Set<String> bookmarks;
  final ValueChanged<String>? onTapAyah;
  final ValueChanged<String>? onHoldAyah;

  const MushafPage({
    super.key,
    required this.data,
    required this.page,
    this.fontSize = 26,
    this.current,
    this.playing,
    this.highlights = const {},
    this.bookmarks = const {},
    this.onTapAyah,
    this.onHoldAyah,
  });

  @override
  State<MushafPage> createState() => _MushafPageState();
}

/// Key of the ayah each text span belongs to, so tests and taps can tell them apart.
class AyahSpan extends TextSpan {
  final String ayahKey;
  final bool isAyahText; // the ayah itself (not its number ornament or the space)
  const AyahSpan({required this.ayahKey, required this.isAyahText, super.text, super.style, super.recognizer});
}

class _MushafPageState extends State<MushafPage> {
  final _recognizers = <GestureRecognizer>[];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  GestureRecognizer? _recognizer(String k) {
    if (widget.onTapAyah == null && widget.onHoldAyah == null) return null;
    final r = AyahGesture(
      onTap: widget.onTapAyah == null ? null : () => widget.onTapAyah!(k),
      onHold: widget.onHoldAyah == null ? null : () => widget.onHoldAyah!(k),
    );
    _recognizers.add(r);
    return r;
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    final pal = context.pal, d = widget.data, p = widget.page;
    final list = d.pages[p];
    final quran = TextStyle(fontFamily: Fonts.quran, fontSize: widget.fontSize, height: 2.1, color: pal.ink);
    final ornament = TextStyle(fontFamily: Fonts.arabicUi, fontSize: widget.fontSize * .8, color: pal.gilt);
    final children = <Widget>[];

    // group the page's ayat by surah: a title and Basmala where a surah begins, then one paragraph
    var i = 0;
    while (i < list.length) {
      final s = list[i].s;
      final group = <AyahRef>[];
      while (i < list.length && list[i].s == s) {
        group.add(list[i++]);
      }
      if (group.first.a == 1) {
        children.add(_SurahTitle(s: s));
        if (s != 1 && s != 9) {
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(d.basmala, textAlign: TextAlign.center, textDirection: TextDirection.rtl,
                style: quran.copyWith(fontSize: widget.fontSize * .92), key: ValueKey('basmala-$s')),
          ));
        }
      }
      final spans = <InlineSpan>[];
      for (final r in group) {
        final k = r.key;
        Color? bg = widget.highlights[k];
        if (widget.current == k) bg = pal.cur;
        if (widget.playing == k) bg = pal.play;
        final rec = _recognizer(k);
        final st = bg == null ? quran : quran.copyWith(backgroundColor: bg);
        spans.add(AyahSpan(ayahKey: k, isAyahText: true, text: d.text(r.s, r.a), style: st, recognizer: rec));
        spans.add(AyahSpan(ayahKey: k, isAyahText: false, text: ' ', style: st, recognizer: rec));
        final bm = widget.bookmarks.contains(k);
        spans.add(AyahSpan(
            ayahKey: k,
            isAyahText: false,
            text: '﴿${arabicNumber(r.a)}﴾',
            style: bm ? ornament.copyWith(color: pal.paper, backgroundColor: pal.gilt) : ornament.copyWith(backgroundColor: bg),
            recognizer: rec));
        spans.add(AyahSpan(ayahKey: k, isAyahText: false, text: ' ', style: quran));
      }
      children.add(Text.rich(TextSpan(children: spans),
          key: ValueKey('text-$p-$s'), textAlign: TextAlign.justify, textDirection: TextDirection.rtl));
    }

    final surahs = d.surahsOn(p);
    return Container(
      color: pal.paper,
      padding: const EdgeInsets.all(10),
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border.all(color: pal.frame, width: 1.5)),
        child: Container(
          margin: const EdgeInsets.all(3),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          decoration: BoxDecoration(border: Border.all(color: pal.gilt, width: 1)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // running head: the surahs on the page, and the juz
              Directionality(
                textDirection: TextDirection.rtl,
                child: Row(children: [
                  Expanded(
                      child: Text(surahs.map((s) => 'سورة ${surahAr[s - 1]}').join(' · '),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: Fonts.arabicUi, color: pal.frame, fontSize: 15))),
                  Text('الجزء ${arabicNumber(d.pageJuz[p])}',
                      style: TextStyle(fontFamily: Fonts.arabicUi, color: pal.frame, fontSize: 15)),
                ]),
              ),
              Container(height: 1, margin: const EdgeInsets.only(top: 2, bottom: 8), color: pal.gilt.withValues(alpha: .7)),
              ...children,
              const SizedBox(height: 6),
              Center(
                  child: Text(arabicNumber(p),
                      key: const ValueKey('folio'),
                      style: TextStyle(fontFamily: Fonts.arabicUi, color: pal.frame, fontSize: 16))),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurahTitle extends StatelessWidget {
  final int s;
  const _SurahTitle({required this.s});
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final meta = TextStyle(fontFamily: Fonts.arabicUi, fontSize: 13, color: pal.muted);
    return Container(
      key: ValueKey('surah-$s'),
      margin: const EdgeInsets.fromLTRB(0, 12, 0, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        color: pal.chip,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: pal.frame, width: 1.5),
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(children: [
          SizedBox(width: 56, child: Text(medinan.contains(s) ? 'مدنية' : 'مكية', style: meta)),
          Expanded(
              child: Text('سورة ${surahAr[s - 1]}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: Fonts.arabicUi, fontWeight: FontWeight.bold, fontSize: 20, height: 2, color: pal.frame))),
          SizedBox(
              width: 56,
              child: Text('آياتها ${arabicNumber(surahAyat[s - 1])}', textAlign: TextAlign.left, style: meta)),
        ]),
      ),
    );
  }
}

/// A tap, or a press and hold, on one ayah.
class AyahGesture extends LongPressGestureRecognizer {
  final VoidCallback? onTap, onHold;
  final TapGestureRecognizer _tap = TapGestureRecognizer();
  AyahGesture({this.onTap, this.onHold}) {
    _tap.onTap = onTap;
    onLongPress = onHold;
  }
  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (onTap != null) _tap.addPointer(event);
    if (onHold != null) super.addAllowedPointer(event);
  }

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }
}

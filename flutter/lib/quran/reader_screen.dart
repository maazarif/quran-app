import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme.dart';
import 'meta.dart';
import 'mushaf_page.dart';
import 'quran_data.dart';

/// The Mushaf: one page per screen, turned right to left like the printed book.
///
/// Two fingers zoom the page itself, like a photo, with no limit worth mentioning (40x): the lines and the text
/// size setting stay as they are. While zoomed, one finger moves around the page, the page doesn't turn by
/// swiping (use the arrows), and the next page opens at the same zoom at its top right. The zoom button resets it.
class ReaderScreen extends StatefulWidget {
  final QuranData data;
  const ReaderScreen({super.key, required this.data});
  @override
  State<ReaderScreen> createState() => ReaderScreenState();
}

const maxZoom = 40.0;

class ReaderScreenState extends State<ReaderScreen> {
  late final PageController _pages;
  int page = 1;
  String? current;
  double fontSize = 26;
  double zoom = 1; // the zoom carried from page to page
  final _views = <int, TransformationController>{};
  SharedPreferences? _prefs;

  QuranData get d => widget.data;

  @override
  void initState() {
    super.initState();
    _pages = PageController();
    SharedPreferences.getInstance().then((p) {
      _prefs = p;
      final saved = (p.getInt('page') ?? 1).clamp(1, QuranData.pageCount);
      setState(() {
        current = p.getString('current');
        fontSize = (p.getDouble('fontSize') ?? 26).clamp(18, 44).toDouble();
      });
      if (saved != 1) goTo(saved, animate: false);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    for (final c in _views.values) {
      c.dispose();
    }
    super.dispose();
  }

  void goTo(int p, {bool animate = true}) {
    p = p.clamp(1, QuranData.pageCount);
    if (!_pages.hasClients) return;
    if (animate && (p - page).abs() == 1) {
      _pages.animateToPage(p - 1, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    } else {
      _pages.jumpToPage(p - 1);
    }
  }

  Size _size = Size.zero;
  Matrix4 _openAt(Size size) => zoom > 1
      ? (Matrix4.identity()
        ..translateByDouble(size.width * (1 - zoom), 0, 0, 1)
        ..scaleByDouble(zoom, zoom, 1, 1))
      : Matrix4.identity();

  void _onPageChanged(int i) {
    setState(() => page = i + 1);
    _prefs?.setInt('page', page);
    // the page turned to keeps the zoom, starting at its top right
    final c = _views[page];
    if (c != null && (c.value.getMaxScaleOnAxis() - zoom).abs() > .01) c.value = _openAt(_size);
  }

  void _tap(String k) {
    setState(() => current = current == k ? null : k);
    if (current == null) {
      _prefs?.remove('current');
    } else {
      _prefs?.setString('current', current!);
    }
  }

  TransformationController _viewFor(int p, Size size) {
    return _views.putIfAbsent(p, () {
      // open at the same zoom, at the top right of the page (where a page of the Mushaf begins)
      final c = TransformationController(_openAt(size));
      c.addListener(() {
        if (p != page) return;
        final z = c.value.getMaxScaleOnAxis();
        if ((z - zoom).abs() > .001) setState(() => zoom = z);
      });
      return c;
    });
  }

  void resetZoom() {
    _views[page]?.value = Matrix4.identity();
    setState(() => zoom = 1);
  }

  bool get zoomed => zoom > 1.01;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final surahs = d.surahsOn(page);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: InkWell(
          key: const ValueKey('jump'),
          onTap: _openJump,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(surahs.map((s) => '$s. ${surahEn[s - 1]}').join(' · '),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17), overflow: TextOverflow.ellipsis),
            Text('Page $page of ${QuranData.pageCount} · ${d.juzCaption(page)}',
                key: const ValueKey('where'), style: TextStyle(fontSize: 12.5, color: pal.muted)),
          ]),
        ),
        actions: [
          if (zoomed)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: FilledButton.tonal(
                  key: const ValueKey('zoomReset'), onPressed: resetZoom, child: Text('${(zoom * 100).round()}% · Reset')),
            ),
          IconButton(tooltip: 'Go to', icon: const Icon(Icons.search), onPressed: _openJump),
          IconButton(tooltip: 'Text size', icon: const Icon(Icons.text_fields), onPressed: _openSize),
        ],
      ),
      body: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        _size = size;
        return PageView.builder(
          key: const ValueKey('pages'),
          controller: _pages,
          reverse: true, // the Mushaf opens right to left: the next page comes from the left
          physics: zoomed ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
          itemCount: QuranData.pageCount,
          onPageChanged: _onPageChanged,
          itemBuilder: (context, i) {
            final p = i + 1;
            final view = _viewFor(p, size);
            return InteractiveViewer(
              key: ValueKey('view-$p'),
              transformationController: view,
              constrained: false,
              minScale: 1,
              maxScale: maxZoom,
              boundaryMargin: EdgeInsets.zero,
              panAxis: zoomed ? PanAxis.free : PanAxis.vertical,
              child: SizedBox(
                width: size.width,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: size.height),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 16),
                    child: MushafPage(
                      key: ValueKey('page-$p'),
                      data: d,
                      page: p,
                      fontSize: fontSize,
                      current: current,
                      onTapAyah: _tap,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      }),
      bottomSheet: null,
      persistentFooterButtons: [
        Row(children: [
          TextButton.icon(
              key: const ValueKey('next'),
              onPressed: page < QuranData.pageCount ? () => goTo(page + 1) : null,
              icon: const Icon(Icons.chevron_left),
              label: const Text('Next')),
          const Spacer(),
          TextButton.icon(
              key: const ValueKey('prev'),
              onPressed: page > 1 ? () => goTo(page - 1) : null,
              icon: const Icon(Icons.chevron_right),
              iconAlignment: IconAlignment.end,
              label: const Text('Previous')),
        ])
      ],
    );
  }

  void _openSize() {
    showModalBottomSheet(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, set) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Text size', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const Text('The size the page is laid out at. To look closer without changing the page, pinch with two fingers.',
                style: TextStyle(fontSize: 13)),
            Slider(
              key: const ValueKey('fontSize'),
              min: 18,
              max: 44,
              divisions: 26,
              value: fontSize,
              label: fontSize.round().toString(),
              onChanged: (v) {
                set(() {});
                setState(() => fontSize = v);
                _prefs?.setDouble('fontSize', v);
              },
            ),
          ]),
        );
      }),
    );
  }

  void _openJump() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => _JumpSheet(data: d, page: page, onPick: (p) {
        Navigator.pop(context);
        goTo(p, animate: false);
      }),
    );
  }
}

class _JumpSheet extends StatefulWidget {
  final QuranData data;
  final int page;
  final ValueChanged<int> onPick;
  const _JumpSheet({required this.data, required this.page, required this.onPick});
  @override
  State<_JumpSheet> createState() => _JumpSheetState();
}

class _JumpSheetState extends State<_JumpSheet> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  final _pageField = TextEditingController();

  @override
  void dispose() {
    _tabs.dispose();
    _pageField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    return SizedBox(
      height: MediaQuery.of(context).size.height * .8,
      child: Column(children: [
        TabBar(controller: _tabs, tabs: const [Tab(text: 'Surah'), Tab(text: 'Juz'), Tab(text: 'Page')]),
        Expanded(
          child: TabBarView(controller: _tabs, children: [
            ListView.builder(
              itemCount: 114,
              itemBuilder: (context, i) => ListTile(
                key: ValueKey('surah-item-${i + 1}'),
                leading: Text('${i + 1}'),
                title: Text(surahEn[i]),
                subtitle: Text('${surahAyat[i]} ayat · page ${d.surahStart[i + 1]}'),
                trailing: Text(surahAr[i], style: const TextStyle(fontFamily: Fonts.arabicUi, fontSize: 18)),
                onTap: () => widget.onPick(d.surahStart[i + 1]),
              ),
            ),
            ListView.builder(
              itemCount: 30,
              itemBuilder: (context, i) => ListTile(
                key: ValueKey('juz-item-${i + 1}'),
                title: Text('Juz ${i + 1}'),
                subtitle: Text('Begins at ${juzFirst[i]} · page ${d.juzStart[i + 1]}'),
                onTap: () => widget.onPick(d.juzStart[i + 1]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                TextField(
                  key: const ValueKey('pageField'),
                  controller: _pageField,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: 'Page (1–${QuranData.pageCount})', hintText: '${widget.page}'),
                  onSubmitted: (v) {
                    final n = int.tryParse(v);
                    if (n != null) widget.onPick(n);
                  },
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

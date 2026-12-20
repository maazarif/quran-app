import 'package:flutter/material.dart';
import 'companion/content.dart';
import 'prayer/prayer_screen.dart';
import 'quran/quran_data.dart';
import 'quran/reader_screen.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NoorApp());
}

/// Noor: the Mushaf Reader and the Muslim Companion in one app.
class NoorApp extends StatelessWidget {
  final Future<QuranData>? quran; // tests pass their own
  const NoorApp({super.key, this.quran});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Noor',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: HomeShell(quran: quran ?? QuranData.load()),
    );
  }
}

class HomeShell extends StatefulWidget {
  final Future<QuranData> quran;
  const HomeShell({super.key, required this.quran});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final screens = [
      FutureBuilder<QuranData>(
        future: widget.quran,
        builder: (context, snap) {
          if (snap.hasError) return _Message('The Quran text didn\'t load.', '${snap.error}');
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return ReaderScreen(data: snap.data!);
        },
      ),
      const PrayerScreen(),
      const AthkarScreen(),
      const DuasScreen(),
      const HadithScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: tab, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Quran'),
          NavigationDestination(icon: Icon(Icons.access_time), selectedIcon: Icon(Icons.access_time_filled), label: 'Prayer'),
          NavigationDestination(icon: Icon(Icons.favorite_outline), selectedIcon: Icon(Icons.favorite), label: 'Athkar'),
          NavigationDestination(icon: Icon(Icons.volunteer_activism_outlined), selectedIcon: Icon(Icons.volunteer_activism), label: 'Duas'),
          NavigationDestination(icon: Icon(Icons.auto_stories_outlined), selectedIcon: Icon(Icons.auto_stories), label: 'Hadith'),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String title, body;
  const _Message(this.title, this.body);
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(body, textAlign: TextAlign.center),
            ]),
          ),
        ),
      );
}

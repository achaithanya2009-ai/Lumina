import 'package:flutter/material.dart';
import 'dashboard.dart';
import 'documents.dart';
import 'focus.dart';
import 'history.dart';
import 'library.dart';
import 'media.dart';
import 'personalise.dart';
import 'reader.dart';
import 'settings.dart';
import 'themes.dart';
import 'tools.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;
  int _nonce = 0;
  String? _pendingOpen;
  bool _openPicker = false;

  void _go(int i) => setState(() => _i = i);
  void _openReader({String? path, bool picker = false}) => setState(() {
        _nonce++;
        _pendingOpen = path;
        _openPicker = picker;
        _i = 2;
      });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) {
        final raw = <Widget>[
          Dashboard(onOpenReader: (p, picker) => _openReader(path: p, picker: picker), onGo: _go),
          LibraryPage(onOpen: (p) => _openReader(path: p)),
          ReaderPage(key: ValueKey('reader$_nonce'), initialPath: _pendingOpen, openPicker: _openPicker, active: _i == 2),
          const FocusPage(),
          const ToolsPage(),
          const MorePage(),
        ];
        final pages = [for (int i = 0; i < raw.length; i++) AnimatedOpacity(opacity: i == _i ? 1 : 0, duration: themeController.fade, child: raw[i])];
        const dests = [
          (Icons.home_outlined, Icons.home, 'Home'),
          (Icons.collections_bookmark_outlined, Icons.collections_bookmark, 'Library'),
          (Icons.menu_book_outlined, Icons.menu_book, 'Reader'),
          (Icons.timer_outlined, Icons.timer, 'Focus'),
          (Icons.build_outlined, Icons.build, 'Tools'),
          (Icons.apps, Icons.apps, 'More'),
        ];
        final wide = MediaQuery.of(context).size.width >= 800;
        final body = IndexedStack(index: _i, children: pages);
        if (wide) {
          return Scaffold(
            body: Row(children: [
              NavigationRail(
                selectedIndex: _i,
                labelType: NavigationRailLabelType.all,
                onDestinationSelected: _go,
                leading: const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('LUMINA', style: TextStyle(letterSpacing: 3, fontWeight: FontWeight.w600))),
                destinations: [for (final d in dests) NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3))],
              ),
              Expanded(child: body),
            ]),
          );
        }
        return Scaffold(
          body: SafeArea(child: body),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _i,
            onDestinationSelected: _go,
            destinations: [for (final d in dests) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3)],
          ),
        );
      },
    );
  }
}

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  Widget _card(BuildContext context, IconData icon, String title, String sub, Widget page) => Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(sub),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.all(24), children: [
      Text('More', style: tt.headlineMedium),
      const SizedBox(height: 12),
      _card(context, Icons.photo_filter, 'Media Tools', 'Rotate, crop, resize, adjust and convert images', const MediaPage()),
      _card(context, Icons.picture_as_pdf, 'Document Studio', 'Turn images into a PDF', const DocumentsPage()),
      _card(context, Icons.history, 'Reading History', 'Time read, most opened, bookmarks', const HistoryPage()),
      _card(context, Icons.palette, 'Personalisation Studio', 'Themes, custom colours, text size, animation', const PersonalisePage()),
      _card(context, Icons.settings, 'Settings', 'Reading preferences, backup, privacy, reset', const SettingsPage()),
      const SizedBox(height: 24),
      Text('Not built yet', style: tt.titleLarge),
      const SizedBox(height: 8),
      const Text('OCR (English, Kannada, Sanskrit), PDF merge, split and reorder, screenshot capture, highlights on pages, Windows Focus Assist and Android Do Not Disturb, ambient sounds, custom fonts and background images, encrypted backups, installers.'),
    ]);
  }
}

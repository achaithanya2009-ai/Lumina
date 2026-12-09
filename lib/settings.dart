import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'store.dart';
import 'themes.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const _bgNames = ['Pure Black', 'Dark Navy', 'Charcoal', 'Warm Ivory', 'Parchment', 'Light Grey'];

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final bg = (prefs.getInt('readBg') ?? 0).clamp(0, 5).toInt();
    final secs = (prefs.getInt('slideSecs') ?? 4).clamp(2, 15).toInt();
    final hide = prefs.getBool('hideCursor') ?? true;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        Text('Reading preferences', style: tt.titleLarge),
        const SizedBox(height: 8),
        Row(children: [
          const Text('Default reading background  '),
          DropdownButton<int>(value: bg, items: [for (int i = 0; i < _bgNames.length; i++) DropdownMenuItem(value: i, child: Text(_bgNames[i]))], onChanged: (v) => setState(() => prefs.setInt('readBg', v ?? 0))),
        ]),
        Row(children: [Text('Slideshow: $secs seconds per page'), Expanded(child: Slider(value: secs.toDouble(), min: 2, max: 15, divisions: 13, onChanged: (v) => setState(() => prefs.setInt('slideSecs', v.round()))))]),
        SwitchListTile(title: const Text('Hide mouse cursor in reading mode'), value: hide, onChanged: (v) => setState(() => prefs.setBool('hideCursor', v))),
        const Divider(height: 32),
        Text('Privacy and data', style: tt.titleLarge),
        const SizedBox(height: 8),
        const Text('LUMINA works offline. No account, no tracking, no uploads. Imported files are copied into LUMINA\'s own folder and your originals are never changed.'),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 8, children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.backup),
            label: const Text('Backup settings and notes'),
            onPressed: () async {
              final p = await Store.backup();
              _snack('Backup saved to $p');
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.restore),
            label: const Text('Restore from backup'),
            onPressed: () async {
              final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
              final p = r?.files.single.path;
              if (p == null) return;
              final ok = await Store.restore(p);
              themeController.reload();
              _snack(ok ? 'Restored. Restart the app to see everything.' : 'That file could not be restored.');
            },
          ),
        ]),
        const Text('A backup keeps settings, notes, to-dos, bookmarks, history and the library list. It does not contain the document files themselves.'),
        const Divider(height: 32),
        Text('Reset', style: tt.titleLarge),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.settings_backup_restore),
          label: const Text('Reset preferences'),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Reset preferences?'),
                content: const Text('Theme, text size, animation and reading settings go back to defaults. Your files, notes and history stay.'),
                actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reset'))],
              ),
            );
            if (ok == true) {
              themeController.resetAll();
              setState(() {});
            }
          },
        ),
      ]),
    );
  }
}

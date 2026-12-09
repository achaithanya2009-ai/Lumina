import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'store.dart';

const _months = ['January','February','March','April','May','June','July','August','September','October','November','December'];
const _days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];

class Dashboard extends StatefulWidget {
  final void Function(String? path, bool picker) onOpenReader;
  final void Function(int index) onGo;
  const Dashboard({super.key, required this.onOpenReader, required this.onGo});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  late Timer _t;
  DateTime _now = DateTime.now();
  String _q = '';
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 20), (_) => setState(() => _now = DateTime.now()));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  Widget _thumb(String p) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: isPdf(p)
            ? const SizedBox(width: 48, height: 48, child: Icon(Icons.picture_as_pdf))
            : Image.file(File(p), width: 48, height: 48, fit: BoxFit.cover, cacheWidth: 96, errorBuilder: (_, __, ___) => const SizedBox(width: 48, height: 48, child: Icon(Icons.image))),
      );

  Widget _tile(String p) => Card(
        child: ListTile(
          leading: _thumb(p),
          title: Text(baseName(p), maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => widget.onOpenReader(p, false),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Store.changes,
      builder: (context, _, __) {
        final h = _now.hour;
        final greet = h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
        final mm = _now.minute.toString().padLeft(2, '0');
        final recents = Store.library().where((p) => File(p).existsSync()).toList();
        final favs = Store.favourites().where((p) => File(p).existsSync()).toList();
        final tt = Theme.of(context).textTheme;
        return ListView(padding: const EdgeInsets.all(24), children: [
          Text('LUMINA', style: tt.headlineSmall?.copyWith(letterSpacing: 4)),
          Text('One Space. Everything Organised.', style: tt.bodyMedium),
          const SizedBox(height: 24),
          Text(greet, style: tt.displaySmall),
          Text('${_days[_now.weekday - 1]}, ${_now.day} ${_months[_now.month - 1]} ${_now.year}   ${_now.hour}:$mm', style: tt.titleMedium),
          const SizedBox(height: 24),
          Wrap(spacing: 12, runSpacing: 12, children: [
            FilledButton.icon(onPressed: () => widget.onOpenReader(null, true), icon: const Icon(Icons.upload_file), label: const Text('Upload File')),
            if (recents.isNotEmpty)
              OutlinedButton.icon(onPressed: () => widget.onOpenReader(recents.first, false), icon: const Icon(Icons.play_arrow), label: const Text('Continue Reading')),
          ]),
          const SizedBox(height: 16),
          TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search your library', border: OutlineInputBorder(), isDense: true),
            onChanged: (v) => setState(() => _q = v),
          ),
          if (_q.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final p in recents.where((p) => baseName(p).toLowerCase().contains(_q.trim().toLowerCase())).take(10)) _tile(p),
          ],
          const SizedBox(height: 16),
          Text('Quick Tools', style: tt.titleLarge),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ActionChip(avatar: const Icon(Icons.timer, size: 18), label: const Text('Focus Centre'), onPressed: () => widget.onGo(3)),
            ActionChip(avatar: const Icon(Icons.build, size: 18), label: const Text('Tools'), onPressed: () => widget.onGo(4)),
            ActionChip(avatar: const Icon(Icons.collections_bookmark, size: 18), label: const Text('Library'), onPressed: () => widget.onGo(1)),
            ActionChip(avatar: const Icon(Icons.palette, size: 18), label: const Text('Themes'), onPressed: () => widget.onGo(5)),
            ActionChip(avatar: const Icon(Icons.settings, size: 18), label: const Text('Settings'), onPressed: () => widget.onGo(5)),
          ]),
          const SizedBox(height: 24),
          Text('Reading Statistics', style: tt.titleLarge),
          const SizedBox(height: 8),
          Wrap(spacing: 12, runSpacing: 12, children: [
            _stat('Read today', '${Store.minutes('read', todayOnly: true)} min'),
            _stat('Read in total', '${Store.minutes('read')} min'),
            _stat('Focused today', '${Store.minutes('focus', todayOnly: true)} / ${Store.goal()} min'),
            _stat('Library', '${recents.length} files'),
          ]),
          const SizedBox(height: 24),
          if (favs.isNotEmpty) ...[
            Text('Favourite Documents', style: tt.titleLarge),
            const SizedBox(height: 8),
            for (final p in favs.take(6)) _tile(p),
            const SizedBox(height: 16),
          ],
          Text('Recently Opened', style: tt.titleLarge),
          const SizedBox(height: 8),
          if (recents.isEmpty) const Text('Nothing opened yet.'),
          for (final p in recents.take(8)) _tile(p),
          const SizedBox(height: 16),
          Text('Recent Activity', style: tt.titleLarge),
          const SizedBox(height: 8),
          if (Store.sessions().isEmpty) const Text('No activity yet.'),
          for (final e in Store.sessions().reversed.take(5)) ListTile(dense: true, leading: Icon(e['k'] == 'read' ? Icons.menu_book : Icons.timer), title: Text('${e['k'] == 'read' ? 'Reading' : 'Focus'}: ${(e['s'] as int) ~/ 60} min'), subtitle: Text('${e['d']}')),
        ]);
      },
    );
  }

  Widget _stat(String label, String value) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.titleLarge),
          ]),
        ),
      );
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'store.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Reading History')),
      body: ValueListenableBuilder<int>(
        valueListenable: Store.changes,
        builder: (context, _, __) {
          final sessions = Store.sessions();
          final reads = sessions.where((e) => e['k'] == 'read').toList();
          final byDay = <String, int>{};
          for (final e in reads) {
            byDay[e['d'] as String] = (byDay[e['d']] ?? 0) + (e['s'] as int);
          }
          final days = [for (int i = 6; i >= 0; i--) DateTime.now().subtract(Duration(days: i)).toIso8601String().substring(0, 10)];
          final maxS = days.map((d) => byDay[d] ?? 0).fold<int>(1, (a, b) => b > a ? b : a);
          final opens = Store.opens().entries.where((e) => File(e.key).existsSync()).toList()..sort((a, b) => b.value.compareTo(a.value));
          final bms = Store.allBookmarks().entries.where((e) => e.value.isNotEmpty && File(e.key).existsSync()).toList();
          return ListView(padding: const EdgeInsets.all(24), children: [
            Text('Total reading time: ${Store.minutes('read')} minutes', style: tt.titleLarge),
            Text('Today: ${Store.minutes('read', todayOnly: true)} minutes, ${reads.length} sessions in total'),
            const SizedBox(height: 24),
            Text('Last 7 days', style: tt.titleLarge),
            const SizedBox(height: 8),
            for (final d in days)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  SizedBox(width: 90, child: Text(d.substring(5))),
                  Expanded(child: LinearProgressIndicator(value: (byDay[d] ?? 0) / maxS, minHeight: 10)),
                  const SizedBox(width: 8),
                  SizedBox(width: 60, child: Text('${(byDay[d] ?? 0) ~/ 60} min')),
                ]),
              ),
            const SizedBox(height: 24),
            Text('Most opened documents', style: tt.titleLarge),
            if (opens.isEmpty) const Text('Nothing yet.'),
            for (final e in opens.take(5)) ListTile(dense: true, leading: Icon(isPdf(e.key) ? Icons.picture_as_pdf : Icons.image), title: Text(baseName(e.key), maxLines: 1, overflow: TextOverflow.ellipsis), trailing: Text('${e.value}x')),
            const SizedBox(height: 24),
            Text('Bookmarked pages', style: tt.titleLarge),
            if (bms.isEmpty) const Text('No bookmarks yet.'),
            for (final e in bms) ListTile(dense: true, title: Text(baseName(e.key), maxLines: 1, overflow: TextOverflow.ellipsis), subtitle: Text('Pages ${e.value.join(', ')}')),
            const SizedBox(height: 24),
            Text('Recent sessions', style: tt.titleLarge),
            if (sessions.isEmpty) const Text('No sessions yet.'),
            for (final e in sessions.reversed.take(15)) ListTile(dense: true, leading: Icon(e['k'] == 'read' ? Icons.menu_book : Icons.timer), title: Text('${e['k'] == 'read' ? 'Reading' : 'Focus'}: ${(e['s'] as int) ~/ 60} min ${(e['s'] as int) % 60} s'), subtitle: Text('${e['d']}')),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(Icons.delete_sweep),
              label: const Text('Clear history'),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Clear reading history?'),
                    content: const Text('This removes sessions, open counts, saved positions and bookmarks. Your library files stay.'),
                    actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear'))],
                  ),
                );
                if (ok == true) Store.clearHistory();
              },
            ),
          ]);
        },
      ),
    );
  }
}

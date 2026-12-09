import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'store.dart';

class LibraryPage extends StatefulWidget {
  final void Function(String path) onOpen;
  const LibraryPage({super.key, required this.onOpen});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  String _q = '';
  bool _byName = false;
  bool _favOnly = false;

  Future<void> _import() async {
    final r = await FilePicker.platform.pickFiles(allowMultiple: true, type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'bmp', 'pdf']);
    if (r == null) return;
    var dup = 0, added = 0;
    for (final p in r.paths.whereType<String>()) {
      final dest = await Store.importFile(p);
      if (Store.library().contains(dest)) {
        dup++;
      } else {
        added++;
      }
      Store.touch(dest);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported $added file(s). $dup already in library.')));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Store.changes,
      builder: (context, _, __) {
        var files = Store.library().where((p) => File(p).existsSync()).toList();
        if (_favOnly) files = files.where(Store.isFav).toList();
        if (_q.isNotEmpty) files = files.where((p) => baseName(p).toLowerCase().contains(_q.toLowerCase())).toList();
        if (_byName) files.sort((a, b) => baseName(a).toLowerCase().compareTo(baseName(b).toLowerCase()));
        return Column(children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SizedBox(
                width: 260,
                child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search library', isDense: true, border: OutlineInputBorder()), onChanged: (v) => setState(() => _q = v)),
              ),
              FilledButton.icon(onPressed: _import, icon: const Icon(Icons.add), label: const Text('Import')),
              FilterChip(label: const Text('Favourites'), selected: _favOnly, onSelected: (v) => setState(() => _favOnly = v)),
              FilterChip(label: const Text('Sort by name'), selected: _byName, onSelected: (v) => setState(() => _byName = v)),
            ]),
          ),
          Expanded(
            child: files.isEmpty
                ? const Center(child: Text('No files yet. Tap Import.'))
                : ListView.builder(
                    itemCount: files.length,
                    itemBuilder: (_, i) {
                      final p = files[i];
                      final f = File(p);
                      return ListTile(
                        leading: isPdf(p)
                            ? const SizedBox(width: 48, child: Icon(Icons.picture_as_pdf))
                            : ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.file(f, width: 48, height: 48, fit: BoxFit.cover, cacheWidth: 96, errorBuilder: (_, __, ___) => const Icon(Icons.image))),
                        title: Text(baseName(p), maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${isPdf(p) ? 'PDF' : 'Image'}  ${fmtSize(f.lengthSync())}'),
                        onTap: () => widget.onOpen(p),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(tooltip: 'Favourite', icon: Icon(Store.isFav(p) ? Icons.star : Icons.star_border), onPressed: () => Store.toggleFav(p)),
                          IconButton(tooltip: 'Remove from library (file stays on disk)', icon: const Icon(Icons.delete_outline), onPressed: () => Store.removeFromLibrary(p)),
                        ]),
                      );
                    },
                  ),
          ),
        ]);
      },
    );
  }
}

import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'store.dart';

class DocumentsPage extends StatefulWidget {
  const DocumentsPage({super.key});
  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage> {
  final List<String> _imgs = [];
  final _name = TextEditingController(text: 'My document');
  bool _busy = false;

  Future<void> _add() async {
    final r = await FilePicker.platform.pickFiles(allowMultiple: true, type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png']);
    if (r == null) return;
    setState(() => _imgs.addAll(r.paths.whereType<String>()));
  }

  Future<void> _create() async {
    if (_imgs.isEmpty) return;
    setState(() => _busy = true);
    await Future.delayed(const Duration(milliseconds: 60));
    try {
      final doc = pw.Document();
      for (final p in _imgs) {
        final bytes = await File(p).readAsBytes();
        final image = pw.MemoryImage(bytes);
        doc.addPage(pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (ctx) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
        ));
      }
      final data = await doc.save();
      final dir = await Store.exportsDir();
      final safe = _name.text.trim().replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '_');
      final out = File('${dir.path}${Platform.pathSeparator}${safe.isEmpty ? 'document' : safe}_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await out.writeAsBytes(data);
      Store.touch(out.path);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('PDF created: ${out.path}. It is also in your Library.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not create the PDF: $e')));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Document Studio')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add_photo_alternate), label: const Text('Add images')),
            SizedBox(width: 220, child: TextField(controller: _name, decoration: const InputDecoration(labelText: 'PDF name', border: OutlineInputBorder(), isDense: true))),
            FilledButton.icon(onPressed: (_busy || _imgs.isEmpty) ? null : _create, icon: const Icon(Icons.picture_as_pdf), label: const Text('Create PDF')),
          ]),
        ),
        if (_busy) const LinearProgressIndicator(),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Align(alignment: Alignment.centerLeft, child: Text('Images become PDF pages in this order. Hold and drag to reorder. JPG and PNG only; use Media Tools to convert other formats first.'))),
        Expanded(
          child: _imgs.isEmpty
              ? const Center(child: Text('No images added yet.'))
              : ReorderableListView.builder(
                  itemCount: _imgs.length,
                  onReorder: (a, b) => setState(() {
                    if (b > a) b -= 1;
                    _imgs.insert(b, _imgs.removeAt(a));
                  }),
                  itemBuilder: (_, i) => ListTile(
                    key: ValueKey('${_imgs[i]}#$i'),
                    leading: ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.file(File(_imgs[i]), width: 48, height: 48, fit: BoxFit.cover, cacheWidth: 96, errorBuilder: (_, __, ___) => const Icon(Icons.image))),
                    title: Text('${i + 1}. ${baseName(_imgs[i])}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _imgs.removeAt(i))),
                  ),
                ),
        ),
      ]),
    );
  }
}

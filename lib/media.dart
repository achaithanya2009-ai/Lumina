import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'store.dart';

class MediaPage extends StatefulWidget {
  const MediaPage({super.key});
  @override
  State<MediaPage> createState() => _MediaPageState();
}

class _CropPainter extends CustomPainter {
  final double l, t, r, b;
  _CropPainter(this.l, this.t, this.r, this.b);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = Colors.black54;
    canvas.drawRect(Rect.fromLTRB(0, 0, s.width, t * s.height), p);
    canvas.drawRect(Rect.fromLTRB(0, s.height - b * s.height, s.width, s.height), p);
    canvas.drawRect(Rect.fromLTRB(0, t * s.height, l * s.width, s.height - b * s.height), p);
    canvas.drawRect(Rect.fromLTRB(s.width - r * s.width, t * s.height, s.width, s.height - b * s.height), p);
    final border = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(Rect.fromLTRB(l * s.width, t * s.height, s.width - r * s.width, s.height - b * s.height), border);
  }

  @override
  bool shouldRepaint(_CropPainter o) => o.l != l || o.t != t || o.r != r || o.b != b;
}

class _MediaPageState extends State<MediaPage> {
  String? _path;
  img.Image? _work;
  Uint8List? _preview;
  int _origW = 0, _origH = 0, _fileBytes = 0;
  double _cl = 0, _ct = 0, _cr = 0, _cb = 0;
  double _bright = 1.0, _contrast = 1.0;
  int _quality = 90;
  String _format = 'JPG';
  bool _busy = false;
  final _wCtrl = TextEditingController();

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _run(void Function() job) async {
    setState(() => _busy = true);
    await Future.delayed(const Duration(milliseconds: 60));
    try {
      job();
      _refresh();
    } catch (e) {
      _snack('Something went wrong: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  void _refresh() {
    final w = _work;
    if (w == null) return;
    final small = w.width > 1200 ? img.copyResize(w, width: 1200) : w;
    _preview = Uint8List.fromList(img.encodePng(small));
    _wCtrl.text = '${w.width}';
  }

  Future<void> _open() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'bmp', 'webp', 'tiff', 'tif']);
    final p = r?.files.single.path;
    if (p == null) return;
    await _loadPath(p);
  }

  Future<void> _loadPath(String p) async {
    setState(() => _busy = true);
    await Future.delayed(const Duration(milliseconds: 60));
    final bytes = await File(p).readAsBytes();
    final im = img.decodeImage(bytes);
    if (im == null) {
      _snack('This image format could not be read.');
      setState(() => _busy = false);
      return;
    }
    _path = p;
    _work = im;
    _origW = im.width;
    _origH = im.height;
    _fileBytes = bytes.length;
    _cl = _ct = _cr = _cb = 0;
    _bright = _contrast = 1.0;
    _refresh();
    setState(() => _busy = false);
  }

  void _rotate() => _run(() => _work = img.copyRotate(_work!, angle: 90));

  void _applyCrop() => _run(() {
        final w = _work!;
        final x = (_cl * w.width).round();
        final y = (_ct * w.height).round();
        final cw = ((1 - _cl - _cr) * w.width).round();
        final ch = ((1 - _ct - _cb) * w.height).round();
        if (cw < 1 || ch < 1) throw 'Crop area too small';
        _work = img.copyCrop(w, x: x, y: y, width: cw, height: ch);
        _cl = _ct = _cr = _cb = 0;
      });

  void _applyResize() {
    final nw = int.tryParse(_wCtrl.text);
    if (nw == null || nw < 1 || nw > 20000) {
      _snack('Enter a width between 1 and 20000.');
      return;
    }
    _run(() => _work = img.copyResize(_work!, width: nw));
  }

  void _applyAdjust() => _run(() {
        _work = img.adjustColor(_work!, brightness: _bright, contrast: _contrast);
        _bright = _contrast = 1.0;
      });

  Future<void> _save() async {
    final w = _work;
    if (w == null || _path == null) return;
    setState(() => _busy = true);
    await Future.delayed(const Duration(milliseconds: 60));
    try {
      List<int> bytes;
      String ext;
      switch (_format) {
        case 'PNG':
          bytes = img.encodePng(w);
          ext = 'png';
          break;
        case 'BMP':
          bytes = img.encodeBmp(w);
          ext = 'bmp';
          break;
        default:
          bytes = img.encodeJpg(w, quality: _quality);
          ext = 'jpg';
      }
      final dir = await Store.exportsDir();
      final base = baseName(_path!).split('.').first;
      final out = File('${dir.path}${Platform.pathSeparator}${base}_edited_${DateTime.now().millisecondsSinceEpoch}.$ext');
      await out.writeAsBytes(bytes);
      Store.touch(out.path);
      _snack('Saved a new file: ${out.path}. Your original is unchanged.');
    } catch (e) {
      _snack('Could not save: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final w = _work;
    return Scaffold(
      appBar: AppBar(title: const Text('Media Tools')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 12, runSpacing: 8, children: [
          FilledButton.icon(onPressed: _busy ? null : _open, icon: const Icon(Icons.image), label: const Text('Open image')),
          if (_path != null) OutlinedButton.icon(onPressed: _busy ? null : () => _loadPath(_path!), icon: const Icon(Icons.undo), label: const Text('Revert all changes')),
        ]),
        const SizedBox(height: 12),
        if (_busy) const LinearProgressIndicator(),
        if (w == null) const Padding(padding: EdgeInsets.all(24), child: Text('Open an image to rotate, crop, resize, adjust or convert it. Edits never change the original file; results are saved as new files.')),
        if (w != null && _preview != null) ...[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 380),
              child: AspectRatio(
                aspectRatio: w.width / w.height,
                child: Stack(fit: StackFit.expand, children: [
                  Image.memory(_preview!, fit: BoxFit.fill, gaplessPlayback: true),
                  Positioned.fill(child: CustomPaint(painter: _CropPainter(_cl, _ct, _cr, _cb))),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Information', style: Theme.of(context).textTheme.titleMedium),
          Text('${baseName(_path!)}\nOriginal: $_origW x $_origH px, ${fmtSize(_fileBytes)}\nCurrent: ${w.width} x ${w.height} px'),
          const Divider(height: 32),
          Text('Rotate', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(onPressed: _busy ? null : _rotate, icon: const Icon(Icons.rotate_right), label: const Text('Rotate 90 degrees'))),
          const Divider(height: 32),
          Text('Crop (drag the sliders, then apply)', style: Theme.of(context).textTheme.titleMedium),
          _slider('Left', _cl, (v) => setState(() => _cl = v)),
          _slider('Top', _ct, (v) => setState(() => _ct = v)),
          _slider('Right', _cr, (v) => setState(() => _cr = v)),
          _slider('Bottom', _cb, (v) => setState(() => _cb = v)),
          Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(onPressed: _busy ? null : _applyCrop, icon: const Icon(Icons.crop), label: const Text('Apply crop'))),
          const Divider(height: 32),
          Text('Resize (keeps proportions)', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(children: [
            SizedBox(width: 140, child: TextField(controller: _wCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Width (px)', border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 12),
            OutlinedButton(onPressed: _busy ? null : _applyResize, child: const Text('Apply resize')),
          ]),
          const Divider(height: 32),
          Text('Brightness and contrast', style: Theme.of(context).textTheme.titleMedium),
          Row(children: [const SizedBox(width: 90, child: Text('Brightness')), Expanded(child: Slider(value: _bright, min: 0.5, max: 1.5, onChanged: (v) => setState(() => _bright = v)))]),
          Row(children: [const SizedBox(width: 90, child: Text('Contrast')), Expanded(child: Slider(value: _contrast, min: 0.5, max: 1.5, onChanged: (v) => setState(() => _contrast = v)))]),
          Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(onPressed: _busy ? null : _applyAdjust, icon: const Icon(Icons.tune), label: const Text('Apply adjustment'))),
          const Divider(height: 32),
          Text('Convert and save a new copy', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            DropdownButton<String>(value: _format, items: const [DropdownMenuItem(value: 'JPG', child: Text('JPG')), DropdownMenuItem(value: 'PNG', child: Text('PNG')), DropdownMenuItem(value: 'BMP', child: Text('BMP'))], onChanged: (v) => setState(() => _format = v ?? _format)),
            if (_format == 'JPG') SizedBox(width: 220, child: Row(children: [Text('Quality $_quality'), Expanded(child: Slider(value: _quality.toDouble(), min: 50, max: 100, divisions: 50, onChanged: (v) => setState(() => _quality = v.round())))])),
            FilledButton.icon(onPressed: _busy ? null : _save, icon: const Icon(Icons.save), label: const Text('Save copy')),
          ]),
          const SizedBox(height: 8),
          const Text('Large photos can take a few seconds to process.'),
        ],
      ]),
    );
  }

  Widget _slider(String label, double v, ValueChanged<double> f) => Row(children: [SizedBox(width: 60, child: Text(label)), Expanded(child: Slider(value: v, min: 0, max: 0.45, onChanged: f))]);
}

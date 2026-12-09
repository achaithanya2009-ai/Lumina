import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:window_manager/window_manager.dart';
import 'main.dart' show prefs;
import 'store.dart';

class ReaderPage extends StatefulWidget {
  final String? initialPath;
  final bool openPicker;
  final bool active;
  const ReaderPage({super.key, this.initialPath, this.openPicker = false, this.active = true});
  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final List<String> _files = [];
  int _index = 0;
  int _turns = 0;
  bool _readingMode = false;
  bool _fullscreen = false;
  int _bg = (prefs.getInt('readBg') ?? 0).clamp(0, 5).toInt();
  Timer? _slide;
  DateTime? _readStart;
  PdfViewerController _pdfc = PdfViewerController();
  int _pdfPage = 1;
  int _pdfCount = 0;
  bool _pdfReady = false;
  bool _compare = false;
  int _filter = 0;
  bool _ruler = false;
  double _rulerY = 160;
  Size _viewport = Size.zero;
  final _tc = TransformationController();
  final _focus = FocusNode();
  static const _bgs = [Color(0xFF000000), Color(0xFF0A1630), Color(0xFF2B2B2B), Color(0xFFFFFFF0), Color(0xFFF1E3C6), Color(0xFFD9D9D9)];
  static const _bgNames = ['Pure Black', 'Dark Navy', 'Charcoal', 'Warm Ivory', 'Parchment', 'Light Grey'];
  static const _filterNames = ['No filter', 'Sepia', 'Invert', 'Dim', 'Warm'];
  static const List<List<double>> _filters = [
    [],
    [0.393, 0.769, 0.189, 0, 0, 0.349, 0.686, 0.168, 0, 0, 0.272, 0.534, 0.131, 0, 0, 0, 0, 0, 1, 0],
    [-1, 0, 0, 0, 255, 0, -1, 0, 0, 255, 0, 0, -1, 0, 255, 0, 0, 0, 1, 0],
    [0.7, 0, 0, 0, 0, 0, 0.7, 0, 0, 0, 0, 0, 0.7, 0, 0, 0, 0, 0, 1, 0],
    [1.05, 0, 0, 0, 10, 0, 1, 0, 0, 0, 0, 0, 0.85, 0, 0, 0, 0, 0, 1, 0],
  ];
  bool get _desktop => Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  String get _cur => _files[_index];
  bool get _curPdf => _files.isNotEmpty && isPdf(_cur);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialPath != null) {
        _load([widget.initialPath!]);
      } else if (widget.openPicker) {
        _pick();
      }
    });
  }

  @override
  void didUpdateWidget(ReaderPage old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _focus.requestFocus();
    if (!widget.active && old.active && _readingMode) _toggleReading();
  }

  @override
  void dispose() {
    _slide?.cancel();
    _flushReading();
    _setFullscreen(false);
    _tc.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _flushReading() {
    if (_readStart == null) return;
    final s = DateTime.now().difference(_readStart!).inSeconds;
    if (s >= 5) Store.addSession('read', s);
    _readStart = null;
  }

  void _resetView() {
    _turns = 0;
    _tc.value = Matrix4.identity();
    _pdfc = PdfViewerController();
    _pdfPage = 1;
    _pdfCount = 0;
    _pdfReady = false;
  }

  void _load(List<String> paths) {
    if (paths.isEmpty) return;
    _flushReading();
    var start = 0;
    if (!isPdf(paths.first)) start = Store.getPos('set:${paths.first}').clamp(0, paths.length - 1).toInt();
    setState(() {
      _files
        ..clear()
        ..addAll(paths);
      _index = start;
      _resetView();
    });
    for (final p in paths.reversed) {
      Store.touch(p);
    }
    for (final p in paths) {
      Store.countOpen(p);
    }
    _readStart = DateTime.now();
  }

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(allowMultiple: true, type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'bmp', 'pdf']);
    if (r == null) return;
    final out = <String>[];
    for (final p in r.paths.whereType<String>()) {
      out.add(await Store.importFile(p));
    }
    if (!mounted) return;
    _load(out);
  }

  void _selectFile(int i) => setState(() {
        _index = i;
        _resetView();
      });

  void _go(int d) {
    if (_files.isEmpty) return;
    if (_curPdf) {
      if (_pdfCount == 0) return;
      _pdfc.goToPage(pageNumber: (_pdfPage + d).clamp(1, _pdfCount).toInt());
      return;
    }
    setState(() {
      _index = (_index + d).clamp(0, _files.length - 1).toInt();
      _turns = 0;
      _tc.value = Matrix4.identity();
    });
    Store.setPos('set:${_files.first}', _index);
  }

  void _jump(int n) {
    if (_files.isEmpty) return;
    if (_curPdf) {
      if (_pdfCount > 0) _pdfc.goToPage(pageNumber: n.clamp(1, _pdfCount).toInt());
    } else {
      setState(() {
        _index = (n - 1).clamp(0, _files.length - 1).toInt();
        _tc.value = Matrix4.identity();
      });
      Store.setPos('set:${_files.first}', _index);
    }
  }

  void _zoom(double f) {
    if (_curPdf) {
      f > 1 ? _pdfc.zoomUp() : _pdfc.zoomDown();
      return;
    }
    final cur = _tc.value.getMaxScaleOnAxis();
    final s = (cur * f).clamp(0.25, 8.0) / cur;
    _tc.value = _tc.value.clone()..scale(s);
  }

  void _fit() {
    if (_curPdf) {
      _pdfc.goToPage(pageNumber: _pdfPage);
    } else {
      _tc.value = Matrix4.identity();
    }
  }

  Future<Size?> _imageSize(String path) {
    final c = Completer<Size?>();
    final stream = FileImage(File(path)).resolve(const ImageConfiguration());
    late ImageStreamListener l;
    l = ImageStreamListener((info, _) {
      if (!c.isCompleted) c.complete(Size(info.image.width.toDouble(), info.image.height.toDouble()));
      stream.removeListener(l);
    }, onError: (e, st) {
      if (!c.isCompleted) c.complete(null);
      stream.removeListener(l);
    });
    stream.addListener(l);
    return c.future;
  }

  Future<void> _actualSize() async {
    if (_files.isEmpty || _curPdf || _viewport == Size.zero) return;
    final sz = await _imageSize(_cur);
    if (sz == null) return;
    final iw = _turns.isOdd ? sz.height : sz.width;
    final ih = _turns.isOdd ? sz.width : sz.height;
    final fit = (_viewport.width / iw) < (_viewport.height / ih) ? _viewport.width / iw : _viewport.height / ih;
    final s = (1 / fit).clamp(0.25, 8.0).toDouble();
    final cx = _viewport.width / 2;
    final cy = _viewport.height / 2;
    _tc.value = Matrix4.identity()
      ..translate(cx * (1 - s), cy * (1 - s))
      ..scale(s);
  }

  Future<void> _setFullscreen(bool v) async {
    _fullscreen = v;
    if (_desktop) {
      await windowManager.setFullScreen(v);
    } else {
      await SystemChrome.setEnabledSystemUIMode(v ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
    }
  }

  void _toggleReading() {
    setState(() => _readingMode = !_readingMode);
    _setFullscreen(_readingMode);
  }

  void _toggleSlideshow() {
    if (_slide != null) {
      _slide!.cancel();
      setState(() => _slide = null);
      return;
    }
    if (_files.isEmpty) return;
    final secs = (prefs.getInt('slideSecs') ?? 4).clamp(2, 15).toInt();
    setState(() {
      _slide = Timer.periodic(Duration(seconds: secs), (_) {
        if (_curPdf) {
          _pdfPage >= _pdfCount ? _pdfc.goToPage(pageNumber: 1) : _go(1);
        } else {
          setState(() {
            _index = (_index + 1) % _files.length;
            _tc.value = Matrix4.identity();
          });
        }
      });
    });
  }

  Future<void> _gotoDialog() async {
    final c = TextEditingController();
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Go to page'),
        content: TextField(controller: c, keyboardType: TextInputType.number, autofocus: true, onSubmitted: (s) => Navigator.pop(ctx, int.tryParse(s))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Go'))],
      ),
    );
    if (v != null) _jump(v);
  }

  void _addBookmark() {
    if (_files.isEmpty) return;
    final n = _curPdf ? _pdfPage : _index + 1;
    final l = Store.bookmarks(_cur);
    if (!l.contains(n)) {
      l.add(n);
      l.sort();
      Store.setBookmarks(_cur, l);
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Bookmarked page $n')));
  }

  void _showBookmarks() {
    if (_files.isEmpty) return;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        final l = Store.bookmarks(_cur);
        if (l.isEmpty) return const SizedBox(height: 120, child: Center(child: Text('No bookmarks in this document.')));
        return ListView(children: [
          for (final n in l)
            ListTile(
              title: Text('Page $n'),
              onTap: () {
                Navigator.pop(ctx);
                _jump(n);
              },
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  Store.setBookmarks(_cur, List<int>.from(l)..remove(n));
                  setS(() {});
                },
              ),
            ),
        ]);
      }),
    );
  }

  void _showFiles() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView(children: [
        for (int i = 0; i < _files.length; i++)
          ListTile(
            selected: i == _index,
            leading: Icon(isPdf(_files[i]) ? Icons.picture_as_pdf : Icons.image),
            title: Text(baseName(_files[i]), maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () {
              Navigator.pop(ctx);
              _selectFile(i);
            },
          ),
      ]),
    );
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (!widget.active || e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowRight) {
      _go(1);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _go(-1);
    } else if (k == LogicalKeyboardKey.equal || k == LogicalKeyboardKey.add || k == LogicalKeyboardKey.numpadAdd) {
      _zoom(1.25);
    } else if (k == LogicalKeyboardKey.minus || k == LogicalKeyboardKey.numpadSubtract) {
      _zoom(0.8);
    } else if (k == LogicalKeyboardKey.digit0 || k == LogicalKeyboardKey.numpad0) {
      _fit();
    } else if (k == LogicalKeyboardKey.keyR) {
      setState(() => _turns = (_turns + 1) % 4);
    } else if (k == LogicalKeyboardKey.keyF) {
      _toggleReading();
    } else if (k == LogicalKeyboardKey.space) {
      _toggleSlideshow();
    } else if (k == LogicalKeyboardKey.f11) {
      _setFullscreen(!_fullscreen);
    } else if (k == LogicalKeyboardKey.escape && _readingMode) {
      _toggleReading();
    } else if (k == LogicalKeyboardKey.keyO && HardwareKeyboard.instance.isControlPressed) {
      _pick();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget _pdfView(Color bg) {
    return PdfViewer.file(
      _cur,
      key: ValueKey(_cur),
      controller: _pdfc,
      params: PdfViewerParams(
        backgroundColor: bg,
        onViewerReady: (doc, c) async {
          final saved = Store.getPos(_cur);
          if (mounted) setState(() => _pdfCount = doc.pages.length);
          if (saved > 1) await c.goToPage(pageNumber: saved.clamp(1, doc.pages.length).toInt());
          _pdfReady = true;
        },
        onPageChanged: (n) {
          if (n == null || !_pdfReady) return;
          setState(() => _pdfPage = n);
          Store.setPos(_cur, n);
        },
      ),
    );
  }

  Widget _imageView(String path, Color fg, {bool controlled = true}) {
    return InteractiveViewer(
      key: ValueKey('iv$path$controlled'),
      transformationController: controlled ? _tc : null,
      minScale: 0.25,
      maxScale: 8,
      boundaryMargin: const EdgeInsets.all(double.infinity),
      child: Center(
        child: RotatedBox(
          quarterTurns: _turns,
          child: Image.file(File(path), fit: BoxFit.contain, filterQuality: FilterQuality.high, errorBuilder: (_, __, ___) => Text('Could not open this file.', style: TextStyle(color: fg))),
        ),
      ),
    );
  }

  List<Widget> _rulerWidgets(double h) {
    final y = _rulerY.clamp(0.0, h - 56).toDouble();
    return [
      Positioned(left: 0, right: 0, top: 0, height: y, child: IgnorePointer(child: Container(color: Colors.black54))),
      Positioned(left: 0, right: 0, top: y + 56, bottom: 0, child: IgnorePointer(child: Container(color: Colors.black54))),
      Positioned(
        left: 0,
        right: 0,
        top: y,
        height: 56,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragUpdate: (d) => setState(() => _rulerY += d.delta.dy),
          child: Container(decoration: BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: Colors.amber.withOpacity(0.7), width: 2)))),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bg = _bgs[_bg];
    final dark = bg.computeLuminance() < 0.5;
    final fg = dark ? Colors.white : Colors.black87;
    Widget content;
    if (_files.isEmpty) {
      content = Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.menu_book, size: 64, color: fg),
          const SizedBox(height: 12),
          Text('Open images or PDFs to begin reading', style: TextStyle(color: fg)),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _pick, icon: const Icon(Icons.upload_file), label: const Text('Open Files')),
        ]),
      );
    } else if (_curPdf) {
      content = GestureDetector(onDoubleTap: _toggleReading, child: _pdfView(bg));
    } else if (_compare && _files.length > 1) {
      final other = _files[(_index + 1) % _files.length];
      content = GestureDetector(
        onDoubleTap: _toggleReading,
        child: Row(children: [
          Expanded(child: _imageView(_cur, fg)),
          Container(width: 2, color: Colors.grey),
          Expanded(child: _imageView(other, fg, controlled: false)),
        ]),
      );
    } else {
      content = GestureDetector(onDoubleTap: _toggleReading, child: _imageView(_cur, fg));
    }
    if (_filter != 0 && _files.isNotEmpty) {
      content = ColorFiltered(colorFilter: ColorFilter.matrix(_filters[_filter]), child: content);
    }
    final stacked = LayoutBuilder(builder: (ctx, cons) {
      _viewport = cons.biggest;
      return Stack(children: [
        Positioned.fill(child: content),
        if (_ruler) ..._rulerWidgets(cons.maxHeight),
      ]);
    });
    final counter = _files.isEmpty ? '0 / 0' : _curPdf ? '$_pdfPage / $_pdfCount' : '${_index + 1} / ${_files.length}';
    final hideCursor = prefs.getBool('hideCursor') ?? true;
    return Focus(
      focusNode: _focus,
      autofocus: widget.active,
      canRequestFocus: widget.active,
      onKeyEvent: _key,
      child: MouseRegion(
        cursor: (_readingMode && hideCursor) ? SystemMouseCursors.none : MouseCursor.defer,
        child: Container(
          color: bg,
          child: Column(children: [
            if (!_readingMode)
              Material(
                color: Colors.transparent,
                child: IconTheme(
                  data: IconThemeData(color: fg),
                  child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                    IconButton(tooltip: 'Open (Ctrl+O)', onPressed: _pick, icon: const Icon(Icons.folder_open)),
                    if (_files.length > 1) IconButton(tooltip: 'Files', onPressed: _showFiles, icon: const Icon(Icons.collections)),
                    IconButton(tooltip: 'Previous', onPressed: () => _go(-1), icon: const Icon(Icons.chevron_left)),
                    TextButton(onPressed: _gotoDialog, child: Text(counter, style: TextStyle(color: fg))),
                    IconButton(tooltip: 'Next', onPressed: () => _go(1), icon: const Icon(Icons.chevron_right)),
                    IconButton(tooltip: 'Zoom out', onPressed: () => _zoom(0.8), icon: const Icon(Icons.zoom_out)),
                    IconButton(tooltip: 'Zoom in', onPressed: () => _zoom(1.25), icon: const Icon(Icons.zoom_in)),
                    IconButton(tooltip: 'Fit to screen (0)', onPressed: _fit, icon: const Icon(Icons.fit_screen)),
                    if (!_curPdf) IconButton(tooltip: 'Actual size (original resolution)', onPressed: _actualSize, icon: const Icon(Icons.crop_original)),
                    if (!_curPdf) IconButton(tooltip: 'Rotate (R)', onPressed: () => setState(() => _turns = (_turns + 1) % 4), icon: const Icon(Icons.rotate_right)),
                    if (!_curPdf && _files.length > 1) IconButton(tooltip: 'Side-by-side comparison', onPressed: () => setState(() => _compare = !_compare), icon: Icon(_compare ? Icons.vertical_split : Icons.compare)),
                    IconButton(tooltip: 'Slideshow (Space)', onPressed: _toggleSlideshow, icon: Icon(_slide != null ? Icons.pause_circle : Icons.slideshow)),
                    IconButton(tooltip: 'Add bookmark', onPressed: _addBookmark, icon: const Icon(Icons.bookmark_add_outlined)),
                    IconButton(tooltip: 'Bookmarks', onPressed: _showBookmarks, icon: const Icon(Icons.bookmarks_outlined)),
                    IconButton(tooltip: 'Reading ruler', onPressed: () => setState(() => _ruler = !_ruler), icon: Icon(_ruler ? Icons.view_headline : Icons.horizontal_rule)),
                    PopupMenuButton<int>(
                      tooltip: 'Colour filter',
                      icon: Icon(Icons.filter_b_and_w, color: fg),
                      onSelected: (i) => setState(() => _filter = i),
                      itemBuilder: (_) => [for (int i = 0; i < _filterNames.length; i++) PopupMenuItem(value: i, child: Text(_filterNames[i]))],
                    ),
                    PopupMenuButton<int>(
                      tooltip: 'Background',
                      icon: Icon(Icons.wallpaper, color: fg),
                      onSelected: (i) => setState(() => _bg = i),
                      itemBuilder: (_) => [for (int i = 0; i < _bgNames.length; i++) PopupMenuItem(value: i, child: Text(_bgNames[i]))],
                    ),
                    IconButton(tooltip: 'Reading mode (F, double-click)', onPressed: _toggleReading, icon: const Icon(Icons.chrome_reader_mode)),
                  ]),
                ),
              ),
            Expanded(child: stacked),
          ]),
        ),
      ),
    );
  }
}

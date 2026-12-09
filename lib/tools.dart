import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'store.dart';

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Column(children: const [
        TabBar(isScrollable: true, tabs: [Tab(text: 'To-Do'), Tab(text: 'Notes'), Tab(text: 'Calculator'), Tab(text: 'Percentage'), Tab(text: 'Read Aloud')]),
        Expanded(child: TabBarView(children: [TodoTab(), NotesTab(), CalcTab(), PercentTab(), TtsTab()])),
      ]),
    );
  }
}

class TodoTab extends StatefulWidget {
  const TodoTab({super.key});
  @override
  State<TodoTab> createState() => _TodoTabState();
}

class _TodoTabState extends State<TodoTab> {
  late List<Map<String, dynamic>> _items = Store.todos();
  final _c = TextEditingController();
  void _add() {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    setState(() => _items.add({'t': t, 'done': false}));
    Store.setTodos(_items);
    _c.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(child: TextField(controller: _c, decoration: const InputDecoration(hintText: 'New task', border: OutlineInputBorder(), isDense: true), onSubmitted: (_) => _add())),
          const SizedBox(width: 8),
          FilledButton(onPressed: _add, child: const Text('Add')),
        ]),
      ),
      Expanded(
        child: ListView.builder(
          itemCount: _items.length,
          itemBuilder: (_, i) => CheckboxListTile(
            value: _items[i]['done'] as bool,
            title: Text(_items[i]['t'] as String, style: TextStyle(decoration: (_items[i]['done'] as bool) ? TextDecoration.lineThrough : null)),
            secondary: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                setState(() => _items.removeAt(i));
                Store.setTodos(_items);
              },
            ),
            onChanged: (v) {
              setState(() => _items[i]['done'] = v ?? false);
              Store.setTodos(_items);
            },
          ),
        ),
      ),
    ]);
  }
}

class NotesTab extends StatefulWidget {
  const NotesTab({super.key});
  @override
  State<NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<NotesTab> {
  late List<Map<String, dynamic>> _notes = Store.notes();
  String _q = '';
  String _cat = 'All';
  static const cats = ['General', 'Study', 'Important', 'Idea'];

  Future<void> _add() async {
    final c = TextEditingController();
    var cat = 'General';
    String? doc;
    final docs = Store.library();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('New note'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: c, autofocus: true, maxLines: 5),
              const SizedBox(height: 12),
              DropdownButton<String>(value: cat, isExpanded: true, items: [for (final x in cats) DropdownMenuItem(value: x, child: Text(x))], onChanged: (v) => setS(() => cat = v ?? cat)),
              DropdownButton<String?>(
                value: doc,
                isExpanded: true,
                hint: const Text('Link to document (optional)'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('No document')),
                  for (final p in docs) DropdownMenuItem<String?>(value: p, child: Text(baseName(p), overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setS(() => doc = v),
              ),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))],
        ),
      ),
    );
    if (ok != true || c.text.trim().isEmpty) return;
    setState(() => _notes.insert(0, {'t': c.text.trim(), 'c': cat, 'd': doc, 'at': DateTime.now().toIso8601String().substring(0, 10)}));
    Store.setNotes(_notes);
  }

  Future<void> _export() async {
    final dir = await Store.exportsDir();
    final f = File('${dir.path}${Platform.pathSeparator}lumina_notes_${DateTime.now().millisecondsSinceEpoch}.txt');
    final sb = StringBuffer();
    for (final n in _notes) {
      sb.writeln('[${n['c']}] ${n['at'] ?? ''}');
      if (n['d'] != null) sb.writeln('Document: ${baseName(n['d'] as String)}');
      sb.writeln(n['t']);
      sb.writeln();
    }
    await f.writeAsString(sb.toString());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Notes exported to ${f.path}')));
  }

  @override
  Widget build(BuildContext context) {
    final shown = _notes.where((n) => (_cat == 'All' || n['c'] == _cat) && (n['t'] as String).toLowerCase().contains(_q.toLowerCase())).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(width: 240, child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search notes', border: OutlineInputBorder(), isDense: true), onChanged: (v) => setState(() => _q = v))),
          FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Note')),
          OutlinedButton.icon(onPressed: _notes.isEmpty ? null : _export, icon: const Icon(Icons.file_download), label: const Text('Export TXT')),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(spacing: 8, children: [for (final c in ['All', ...cats]) ChoiceChip(label: Text(c), selected: _cat == c, onSelected: (_) => setState(() => _cat = c))]),
      ),
      Expanded(
        child: ListView(children: [
          for (final n in shown)
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: ListTile(
                title: Text(n['t'] as String),
                subtitle: Text('${n['c']}${n['d'] != null ? '  |  ${baseName(n['d'] as String)}' : ''}  ${n['at'] ?? ''}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    setState(() => _notes.remove(n));
                    Store.setNotes(_notes);
                  },
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}

class TtsTab extends StatefulWidget {
  const TtsTab({super.key});
  @override
  State<TtsTab> createState() => _TtsTabState();
}

class _TtsTabState extends State<TtsTab> {
  final FlutterTts _tts = FlutterTts();
  final _c = TextEditingController();
  String _lang = 'en-US';
  double _rate = 0.5;
  bool _speaking = false;

  @override
  void initState() {
    super.initState();
    _tts.setCompletionHandler(() {
      if (mounted) setState(() => _speaking = false);
    });
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  Future<void> _speak() async {
    if (_c.text.trim().isEmpty) return;
    await _tts.setLanguage(_lang);
    await _tts.setSpeechRate(_rate);
    setState(() => _speaking = true);
    await _tts.speak(_c.text);
  }

  Future<void> _stop() async {
    await _tts.stop();
    setState(() => _speaking = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(24), children: [
      TextField(controller: _c, maxLines: 8, decoration: const InputDecoration(hintText: 'Type or paste text to read aloud', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      DropdownButton<String>(
        value: _lang,
        items: const [
          DropdownMenuItem(value: 'en-US', child: Text('English')),
          DropdownMenuItem(value: 'kn-IN', child: Text('Kannada')),
          DropdownMenuItem(value: 'hi-IN', child: Text('Hindi / Devanagari')),
        ],
        onChanged: (v) => setState(() => _lang = v ?? _lang),
      ),
      Row(children: [const Text('Speed'), Expanded(child: Slider(value: _rate, min: 0.1, max: 1.0, onChanged: (v) => setState(() => _rate = v)))]),
      Wrap(spacing: 12, children: [
        FilledButton.icon(onPressed: _speaking ? null : _speak, icon: const Icon(Icons.volume_up), label: const Text('Speak')),
        OutlinedButton.icon(onPressed: _speaking ? _stop : null, icon: const Icon(Icons.stop), label: const Text('Stop')),
      ]),
      const SizedBox(height: 12),
      const Text('Kannada and Hindi need a matching voice installed in your phone or Windows speech settings. If you hear nothing, install that voice first.'),
    ]);
  }
}

class CalcTab extends StatefulWidget {
  const CalcTab({super.key});
  @override
  State<CalcTab> createState() => _CalcTabState();
}

class _CalcTabState extends State<CalcTab> {
  String _d = '0';
  double? _acc;
  String? _op;
  bool _fresh = true;

  String _fmt(double v) => v == v.roundToDouble() && v.abs() < 1e15 ? v.toInt().toString() : double.parse(v.toStringAsFixed(10)).toString();

  double? _apply(double a, double b, String op) {
    switch (op) {
      case '+': return a + b;
      case '-': return a - b;
      case '×': return a * b;
      case '÷': return b == 0 ? null : a / b;
    }
    return b;
  }

  void _press(String k) {
    setState(() {
      if (_d == 'Error' && k != 'C') return;
      if ('0123456789.'.contains(k)) {
        if (_fresh) {
          _d = k == '.' ? '0.' : k;
          _fresh = false;
        } else if (k == '.' && _d.contains('.')) {
        } else {
          _d = _d == '0' && k != '.' ? k : _d + k;
        }
      } else if (k == 'C') {
        _d = '0'; _acc = null; _op = null; _fresh = true;
      } else if (k == '⌫') {
        if (!_fresh) _d = _d.length > 1 ? _d.substring(0, _d.length - 1) : '0';
      } else if (k == '=') {
        if (_acc != null && _op != null) {
          final r = _apply(_acc!, double.parse(_d), _op!);
          _d = r == null ? 'Error' : _fmt(r);
        }
        _acc = null; _op = null; _fresh = true;
      } else {
        final cur = double.parse(_d);
        if (_acc != null && _op != null && !_fresh) {
          final r = _apply(_acc!, cur, _op!);
          if (r == null) { _d = 'Error'; _acc = null; _op = null; _fresh = true; return; }
          _acc = r;
          _d = _fmt(r);
        } else {
          _acc = cur;
        }
        _op = k;
        _fresh = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const keys = ['C', '⌫', '÷', '×', '7', '8', '9', '-', '4', '5', '6', '+', '1', '2', '3', '=', '0', '.'];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(alignment: Alignment.centerRight, padding: const EdgeInsets.all(16), child: Text(_d, style: const TextStyle(fontSize: 44), maxLines: 1)),
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              physics: const NeverScrollableScrollPhysics(),
              children: [for (final k in keys) FilledButton.tonal(onPressed: () => _press(k), child: Text(k, style: const TextStyle(fontSize: 22)))],
            ),
          ]),
        ),
      ),
    );
  }
}

class PercentTab extends StatefulWidget {
  const PercentTab({super.key});
  @override
  State<PercentTab> createState() => _PercentTabState();
}

class _PercentTabState extends State<PercentTab> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final a = double.tryParse(_a.text);
    final b = double.tryParse(_b.text);
    String r1 = '-', r2 = '-';
    if (a != null && b != null) {
      r1 = (a * b / 100).toStringAsFixed(2);
      r2 = b == 0 ? '-' : '${(a / b * 100).toStringAsFixed(2)} %';
    }
    return ListView(padding: const EdgeInsets.all(24), children: [
      TextField(controller: _a, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Value A', border: OutlineInputBorder()), onChanged: (_) => setState(() {})),
      const SizedBox(height: 12),
      TextField(controller: _b, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Value B', border: OutlineInputBorder()), onChanged: (_) => setState(() {})),
      const SizedBox(height: 24),
      Text('A % of B = $r1', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      Text('A is what % of B = $r2', style: Theme.of(context).textTheme.titleLarge),
    ]);
  }
}

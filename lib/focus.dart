import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'store.dart';

class FocusPage extends StatefulWidget {
  const FocusPage({super.key});
  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  static const names = ['Pomodoro 25', 'Study 50', 'Break 5', 'Custom', 'Stopwatch'];
  int _m = 0;
  int _custom = 30;
  Timer? _tick;
  bool _running = false;
  Duration _remaining = const Duration(minutes: 25);
  DateTime? _endAt;
  Duration _accum = Duration.zero;
  DateTime? _swStart;

  int get _planned => switch (_m) { 0 => 25, 1 => 50, 2 => 5, 3 => _custom, _ => 0 };
  Duration get _elapsed => _accum + (_swStart != null ? DateTime.now().difference(_swStart!) : Duration.zero);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _reset() {
    _tick?.cancel();
    _running = false;
    _accum = Duration.zero;
    _swStart = null;
    _endAt = null;
    _remaining = Duration(minutes: _planned);
  }

  void _select(int i) => setState(() {
        _m = i;
        _reset();
      });

  void _start() {
    if (_m == 4) {
      _swStart = DateTime.now();
    } else {
      if (_remaining <= Duration.zero) return;
      _endAt = DateTime.now().add(_remaining);
    }
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_m == 4) {
        setState(() {});
        return;
      }
      final r = _endAt!.difference(DateTime.now());
      if (r <= Duration.zero) {
        _finish();
      } else {
        setState(() => _remaining = r);
      }
    });
    setState(() => _running = true);
  }

  void _pause() {
    _tick?.cancel();
    if (_m == 4) {
      _accum = _elapsed;
      _swStart = null;
    } else {
      _remaining = _endAt!.difference(DateTime.now());
    }
    setState(() => _running = false);
  }

  void _finish() {
    _tick?.cancel();
    if (_m != 2) Store.addSession('focus', _planned * 60);
    SystemSound.play(SystemSoundType.alert);
    setState(() {
      _running = false;
      _remaining = Duration.zero;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_m == 2 ? 'Break finished' : 'Session complete')));
  }

  void _saveStopwatch() {
    final s = _elapsed.inSeconds;
    if (s >= 60) Store.addSession('focus', s);
    setState(_reset);
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Future<int?> _askInt(String title, int initial) {
    final c = TextEditingController(text: '$initial');
    return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: TextInputType.number, autofocus: true),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final shown = _m == 4 ? _elapsed : _remaining;
    return ValueListenableBuilder<int>(
      valueListenable: Store.changes,
      builder: (context, _, __) {
        final today = Store.minutes('focus', todayOnly: true);
        final goal = Store.goal();
        final hist = Store.sessions().where((e) => e['k'] == 'focus').toList().reversed.take(8).toList();
        return ListView(padding: const EdgeInsets.all(24), children: [
          Text('Focus Centre', style: tt.headlineMedium),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (int i = 0; i < names.length; i++) ChoiceChip(label: Text(names[i]), selected: _m == i, onSelected: (_) => _select(i)),
          ]),
          if (_m == 3)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () async {
                  final v = await _askInt('Minutes', _custom);
                  if (v != null && v > 0 && v <= 600) {
                    setState(() {
                      _custom = v;
                      _reset();
                    });
                  }
                },
                child: Text('Set minutes ($_custom)'),
              ),
            ),
          const SizedBox(height: 24),
          Center(child: Text(_fmt(shown), style: const TextStyle(fontSize: 80, fontWeight: FontWeight.w300, fontFeatures: [FontFeature.tabularFigures()]))),
          const SizedBox(height: 16),
          Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
            FilledButton.icon(onPressed: _running ? _pause : _start, icon: Icon(_running ? Icons.pause : Icons.play_arrow), label: Text(_running ? 'Pause' : 'Start')),
            OutlinedButton.icon(onPressed: () => setState(_reset), icon: const Icon(Icons.restart_alt), label: const Text('Reset')),
            if (_m == 4) OutlinedButton.icon(onPressed: _saveStopwatch, icon: const Icon(Icons.save), label: const Text('Save session')),
          ]),
          const SizedBox(height: 32),
          Text('Daily study goal', style: tt.titleLarge),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: (today / goal).clamp(0.0, 1.0).toDouble(), minHeight: 10),
          const SizedBox(height: 6),
          Row(children: [
            Text('$today of $goal minutes today'),
            TextButton(
              onPressed: () async {
                final v = await _askInt('Daily goal (minutes)', goal);
                if (v != null && v > 0) Store.setGoal(v);
              },
              child: const Text('Change'),
            ),
          ]),
          const SizedBox(height: 24),
          Text('Focus session history', style: tt.titleLarge),
          const SizedBox(height: 8),
          if (hist.isEmpty) const Text('No completed sessions yet.'),
          for (final e in hist) ListTile(dense: true, leading: const Icon(Icons.check_circle_outline), title: Text('${(e['s'] as int) ~/ 60} min'), subtitle: Text('${e['d']}')),
          const SizedBox(height: 16),
          const Text('Note: Windows Focus Assist and Android Do Not Disturb integration are not included yet.'),
        ]);
      },
    );
  }
}

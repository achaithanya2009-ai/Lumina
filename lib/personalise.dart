import 'package:flutter/material.dart';
import 'themes.dart';

class PersonalisePage extends StatefulWidget {
  const PersonalisePage({super.key});
  @override
  State<PersonalisePage> createState() => _PersonalisePageState();
}

class _PersonalisePageState extends State<PersonalisePage> {
  static const _slots = ['Background', 'Surface (cards, bars)', 'Text', 'Accent'];
  static const _swatches = [
    0xFF000000, 0xFFFFFFFF, 0xFF0A1630, 0xFF12214A, 0xFF23262B, 0xFF05261D,
    0xFF3B1F2B, 0xFF2B2B2B, 0xFFFAF6EA, 0xFFF1E3C6, 0xFFEAF4FB, 0xFFD9D9D9,
    0xFFD4B26A, 0xFFD4AF37, 0xFFB08D3C, 0xFF8B5E2B, 0xFFC0C0C0, 0xFF3A9BD9,
    0xFFE57373, 0xFF81C784, 0xFFBA68C8, 0xFFFF8A65, 0xFF4DB6AC, 0xFFF3E9D2,
  ];
  late final List<TextEditingController> _hex = List.generate(4, (i) => TextEditingController(text: _toHex(themeController.custom[i])));

  String _toHex(int argb) => (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  void _pick(int slot, int argb) {
    themeController.setCustom(slot, argb);
    _hex[slot].text = _toHex(argb);
  }

  void _typed(int slot, String s) {
    final v = int.tryParse(s.replaceAll('#', '').trim(), radix: 16);
    if (v != null && s.replaceAll('#', '').trim().length == 6) themeController.setCustom(slot, 0xFF000000 | v);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Personalisation Studio')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          Text('Themes', style: tt.titleLarge),
          const SizedBox(height: 8),
          for (int i = 0; i < palettes.length; i++)
            Card(
              child: ListTile(
                leading: Row(mainAxisSize: MainAxisSize.min, children: [CircleAvatar(radius: 12, backgroundColor: palettes[i].bg), const SizedBox(width: 4), CircleAvatar(radius: 12, backgroundColor: palettes[i].accent)]),
                title: Text(palettes[i].name),
                trailing: themeController.index == i ? const Icon(Icons.check_circle) : null,
                onTap: () => themeController.set(i),
              ),
            ),
          Card(
            child: ListTile(
              leading: Row(mainAxisSize: MainAxisSize.min, children: [CircleAvatar(radius: 12, backgroundColor: Color(themeController.custom[0])), const SizedBox(width: 4), CircleAvatar(radius: 12, backgroundColor: Color(themeController.custom[3]))]),
              title: const Text('Custom Theme (edit below)'),
              trailing: themeController.index == customIndex ? const Icon(Icons.check_circle) : null,
              onTap: () => themeController.set(customIndex),
            ),
          ),
          const SizedBox(height: 24),
          Text('Custom Theme Studio', style: tt.titleLarge),
          const Text('Tap a colour or type a 6-digit hex code such as D4B26A. Changes apply at once.'),
          for (int s = 0; s < 4; s++) ...[
            const SizedBox(height: 16),
            Text(_slots[s], style: tt.titleMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in _swatches)
                InkWell(
                  onTap: () => _pick(s, c),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: themeController.custom[s] == c ? Colors.white : Colors.grey, width: themeController.custom[s] == c ? 3 : 1)),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            SizedBox(width: 160, child: TextField(controller: _hex[s], maxLength: 7, decoration: const InputDecoration(prefixText: '#', labelText: 'Hex', border: OutlineInputBorder(), isDense: true, counterText: ''), onChanged: (v) => _typed(s, v))),
          ],
          const SizedBox(height: 32),
          Text('Text size', style: tt.titleLarge),
          Slider(value: themeController.fontScale, min: 0.8, max: 1.5, divisions: 14, label: themeController.fontScale.toStringAsFixed(2), onChanged: themeController.setFontScale),
          Text('Button corner roundness', style: tt.titleLarge),
          Slider(value: themeController.radius, min: 0, max: 28, divisions: 28, label: themeController.radius.round().toString(), onChanged: themeController.setRadius),
          const SizedBox(height: 16),
          Text('Animation', style: tt.titleLarge),
          SwitchListTile(title: const Text('Animations'), subtitle: const Text('Startup fade and page fade'), value: themeController.animations, onChanged: themeController.setAnimations),
          SwitchListTile(title: const Text('Reduced motion'), subtitle: const Text('Turns all animation off'), value: themeController.reducedMotion, onChanged: themeController.setReduced),
          Row(children: [const Text('Speed'), Expanded(child: Slider(value: themeController.animSpeed, min: 0.5, max: 2.0, divisions: 6, label: '${themeController.animSpeed.toStringAsFixed(2)}x', onChanged: themeController.setAnimSpeed))]),
          const SizedBox(height: 16),
          const Text('Fonts, animated backgrounds and background images are not available yet.'),
        ]),
      ),
    );
  }
}

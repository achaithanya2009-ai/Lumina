import 'package:flutter/material.dart';
import 'main.dart';

class LuminaPalette {
  final String name;
  final Color bg, surface, text, accent;
  final Brightness brightness;
  const LuminaPalette(this.name, this.bg, this.surface, this.text, this.accent, this.brightness);

  ThemeData toThemeData(double radius) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
      surface: surface,
      primary: accent,
      onSurface: text,
    );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      cardColor: surface,
      appBarTheme: AppBarTheme(backgroundColor: surface, foregroundColor: text),
      navigationRailTheme: NavigationRailThemeData(backgroundColor: surface),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: surface),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: shape)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: shape)),
      textTheme: ThemeData(brightness: brightness).textTheme.apply(bodyColor: text, displayColor: text),
    );
  }
}

const palettes = <LuminaPalette>[
  LuminaPalette('Royal Navy + Champagne Gold', Color(0xFF0A1630), Color(0xFF12214A), Color(0xFFF3E9D2), Color(0xFFD4B26A), Brightness.dark),
  LuminaPalette('Pure Black + Silver', Color(0xFF000000), Color(0xFF111111), Color(0xFFE0E0E0), Color(0xFFC0C0C0), Brightness.dark),
  LuminaPalette('Ivory + Antique Gold', Color(0xFFFAF6EA), Color(0xFFF1EAD2), Color(0xFF3B3322), Color(0xFFB08D3C), Brightness.light),
  LuminaPalette('Arctic Blue + White', Color(0xFFEAF4FB), Color(0xFFFFFFFF), Color(0xFF12324A), Color(0xFF3A9BD9), Brightness.light),
  LuminaPalette('Graphite + Platinum', Color(0xFF23262B), Color(0xFF2F3338), Color(0xFFE5E4E2), Color(0xFFB9BCC0), Brightness.dark),
  LuminaPalette('Emerald + Gold', Color(0xFF05261D), Color(0xFF0B3A2B), Color(0xFFF1E7C6), Color(0xFFD4AF37), Brightness.dark),
  LuminaPalette('Warm Sepia + Parchment', Color(0xFFF1E3C6), Color(0xFFE6D3AA), Color(0xFF4A3520), Color(0xFF8B5E2B), Brightness.light),
  LuminaPalette('Minimal Pure White', Color(0xFFFFFFFF), Color(0xFFF5F5F5), Color(0xFF111111), Color(0xFF444444), Brightness.light),
];

const customIndex = 8;
const _defaultCustom = [0xFF0A1630, 0xFF12214A, 0xFFF3E9D2, 0xFFD4B26A];

class ThemeController extends ChangeNotifier {
  int _index = 0;
  double fontScale = 1.0;
  double radius = 12;
  bool animations = true;
  double animSpeed = 1.0;
  bool reducedMotion = false;
  List<int> custom = List<int>.from(_defaultCustom);

  ThemeController() {
    _load();
  }

  void _load() {
    _index = prefs.getInt('theme') ?? 0;
    fontScale = prefs.getDouble('fontScale') ?? 1.0;
    radius = prefs.getDouble('radius') ?? 12;
    animations = prefs.getBool('anim') ?? true;
    animSpeed = prefs.getDouble('animSpeed') ?? 1.0;
    reducedMotion = prefs.getBool('reduced') ?? false;
    final c = prefs.getStringList('custom');
    custom = (c != null && c.length == 4) ? c.map((e) => int.tryParse(e) ?? 0xFF000000).toList() : List<int>.from(_defaultCustom);
  }

  int get index => _index;

  LuminaPalette get current {
    if (_index == customIndex) {
      final bg = Color(custom[0]);
      return LuminaPalette('Custom', bg, Color(custom[1]), Color(custom[2]), Color(custom[3]), bg.computeLuminance() < 0.5 ? Brightness.dark : Brightness.light);
    }
    return palettes[_index.clamp(0, palettes.length - 1).toInt()];
  }

  Duration get fade => Duration(milliseconds: (animations && !reducedMotion) ? (250 / animSpeed).round() : 0);

  void set(int i) {
    _index = i;
    prefs.setInt('theme', i);
    notifyListeners();
  }

  void setCustom(int slot, int argb) {
    custom[slot] = argb;
    prefs.setStringList('custom', custom.map((e) => e.toString()).toList());
    _index = customIndex;
    prefs.setInt('theme', customIndex);
    notifyListeners();
  }

  void setFontScale(double v) {
    fontScale = v;
    prefs.setDouble('fontScale', v);
    notifyListeners();
  }

  void setRadius(double v) {
    radius = v;
    prefs.setDouble('radius', v);
    notifyListeners();
  }

  void setAnimations(bool v) {
    animations = v;
    prefs.setBool('anim', v);
    notifyListeners();
  }

  void setAnimSpeed(double v) {
    animSpeed = v;
    prefs.setDouble('animSpeed', v);
    notifyListeners();
  }

  void setReduced(bool v) {
    reducedMotion = v;
    prefs.setBool('reduced', v);
    notifyListeners();
  }

  void resetAll() {
    for (final k in ['theme', 'fontScale', 'radius', 'anim', 'animSpeed', 'reduced', 'custom', 'readBg', 'slideSecs', 'hideCursor']) {
      prefs.remove(k);
    }
    _load();
    notifyListeners();
  }

  void reload() {
    _load();
    notifyListeners();
  }
}

final themeController = ThemeController();

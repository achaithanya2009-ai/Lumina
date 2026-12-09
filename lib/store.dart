import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'main.dart';

bool isPdf(String p) => p.toLowerCase().endsWith('.pdf');
String baseName(String p) => p.split(RegExp(r'[\\/]')).last;
String fmtSize(int b) {
  if (b < 1024) return '$b B';
  if (b < 1048576) return '${(b / 1024).toStringAsFixed(0)} KB';
  return '${(b / 1048576).toStringAsFixed(1)} MB';
}

class Store {
  static final ValueNotifier<int> changes = ValueNotifier(0);
  static void _bump() => changes.value++;
  static dynamic _read(String k, dynamic def) {
    final s = prefs.getString(k);
    if (s == null) return def;
    try {
      return jsonDecode(s);
    } catch (_) {
      return def;
    }
  }

  static void _write(String k, Object v) => prefs.setString(k, jsonEncode(v));
  static String today() => DateTime.now().toIso8601String().substring(0, 10);

  // Library
  static List<String> library() => List<String>.from(_read('library', <dynamic>[]));
  static void touch(String p) {
    final l = library()..remove(p);
    l.insert(0, p);
    _write('library', l.take(500).toList());
    _bump();
  }

  static void removeFromLibrary(String p) {
    _write('library', library()..remove(p));
    _write('favs', favourites()..remove(p));
    _bump();
  }

  static List<String> favourites() => List<String>.from(_read('favs', <dynamic>[]));
  static bool isFav(String p) => favourites().contains(p);
  static void toggleFav(String p) {
    final f = favourites();
    f.contains(p) ? f.remove(p) : f.add(p);
    _write('favs', f);
    _bump();
  }

  // Copies the picked file into LUMINA's own folder. The original is never touched.
  static Future<String> importFile(String src) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}lumina_library');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    if (src.startsWith(dir.path)) return src;
    final name = baseName(src);
    var dest = File('${dir.path}${Platform.pathSeparator}$name');
    final srcLen = File(src).lengthSync();
    if (dest.existsSync()) {
      if (dest.lengthSync() == srcLen) return dest.path; // duplicate
      dest = File('${dir.path}${Platform.pathSeparator}${DateTime.now().millisecondsSinceEpoch}_$name');
    }
    await File(src).copy(dest.path);
    return dest.path;
  }

  // Reading positions and bookmarks
  static int getPos(String key) {
    final v = (_read('pos', <String, dynamic>{}) as Map)[key];
    return v is int ? v : 0;
  }

  static void setPos(String key, int v) {
    final m = Map<String, dynamic>.from(_read('pos', <String, dynamic>{}));
    m[key] = v;
    _write('pos', m);
  }

  static List<int> bookmarks(String key) {
    final m = Map<String, dynamic>.from(_read('bm', <String, dynamic>{}));
    return List<int>.from(m[key] ?? <int>[]);
  }

  static void setBookmarks(String key, List<int> v) {
    final m = Map<String, dynamic>.from(_read('bm', <String, dynamic>{}));
    m[key] = v;
    _write('bm', m);
  }

  // Sessions (kind: read or focus)
  static void addSession(String kind, int seconds) {
    final l = List<dynamic>.from(_read('sessions', <dynamic>[]));
    l.add({'d': today(), 's': seconds, 'k': kind, 't': DateTime.now().toIso8601String()});
    _write('sessions', l.length > 500 ? l.sublist(l.length - 500) : l);
    _bump();
  }

  static List<Map<String, dynamic>> sessions() =>
      List<dynamic>.from(_read('sessions', <dynamic>[])).map((e) => Map<String, dynamic>.from(e)).toList();

  static int minutes(String kind, {bool todayOnly = false}) {
    var s = 0;
    for (final e in sessions()) {
      if (e['k'] == kind && (!todayOnly || e['d'] == today())) s += e['s'] as int;
    }
    return s ~/ 60;
  }

  static int goal() => prefs.getInt('goal') ?? 120;
  static void setGoal(int m) {
    prefs.setInt('goal', m);
    _bump();
  }

  static void clearHistory() {
    prefs.remove('opens');
    prefs.remove('sessions');
    prefs.remove('pos');
    prefs.remove('bm');
    _bump();
  }

  // To-do and notes
  static List<Map<String, dynamic>> todos() =>
      List<dynamic>.from(_read('todos', <dynamic>[])).map((e) => Map<String, dynamic>.from(e)).toList();
  static void setTodos(List<Map<String, dynamic>> v) => _write('todos', v);
  static List<Map<String, dynamic>> notes() {
    final raw = List<dynamic>.from(_read('notes', <dynamic>[]));
    return raw.map((e) => e is String ? <String, dynamic>{'t': e, 'c': 'General', 'd': null} : Map<String, dynamic>.from(e)).toList();
  }

  static void setNotes(List<Map<String, dynamic>> v) => _write('notes', v);

  // Open counts, bookmarks overview
  static void countOpen(String p) {
    final m = Map<String, dynamic>.from(_read('opens', <String, dynamic>{}));
    m[p] = ((m[p] is int) ? m[p] as int : 0) + 1;
    _write('opens', m);
  }

  static Map<String, int> opens() {
    final m = Map<String, dynamic>.from(_read('opens', <String, dynamic>{}));
    return {for (final e in m.entries) e.key: (e.value is int) ? e.value as int : 0};
  }

  static Map<String, List<int>> allBookmarks() {
    final m = Map<String, dynamic>.from(_read('bm', <String, dynamic>{}));
    return {for (final e in m.entries) e.key: List<int>.from(e.value as List)};
  }

  // Exports folder (new files made by LUMINA go here; originals are never changed)
  static Future<Directory> exportsDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}lumina_exports');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  // Backup of settings, notes, history (not the document files themselves)
  static Future<String> backup() async {
    final data = <String, dynamic>{for (final k in prefs.getKeys()) k: prefs.get(k)};
    final dir = await exportsDir();
    final f = File('${dir.path}${Platform.pathSeparator}lumina_backup_${DateTime.now().millisecondsSinceEpoch}.json');
    await f.writeAsString(jsonEncode(data));
    return f.path;
  }

  static Future<bool> restore(String path) async {
    try {
      final data = Map<String, dynamic>.from(jsonDecode(await File(path).readAsString()));
      for (final e in data.entries) {
        final v = e.value;
        if (v is String) {
          await prefs.setString(e.key, v);
        } else if (v is int) {
          await prefs.setInt(e.key, v);
        } else if (v is double) {
          await prefs.setDouble(e.key, v);
        } else if (v is bool) {
          await prefs.setBool(e.key, v);
        } else if (v is List) {
          await prefs.setStringList(e.key, List<String>.from(v));
        }
      }
      _bump();
      return true;
    } catch (_) {
      return false;
    }
  }
}

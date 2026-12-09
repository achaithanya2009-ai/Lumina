import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';
import 'themes.dart';
import 'shell.dart';

late SharedPreferences prefs;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
  }
  runApp(const LuminaApp());
}

class LuminaApp extends StatelessWidget {
  const LuminaApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) => MaterialApp(
        title: 'LUMINA',
        debugShowCheckedModeBanner: false,
        theme: themeController.current.toThemeData(themeController.radius),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(themeController.fontScale)),
          child: child!,
        ),
        home: TweenAnimationBuilder<double>(
          tween: Tween(begin: themeController.fade == Duration.zero ? 1.0 : 0.0, end: 1.0),
          duration: themeController.fade * 3,
          builder: (context, v, child) => Opacity(opacity: v, child: child),
          child: const Shell(),
        ),
      ),
    );
  }
}

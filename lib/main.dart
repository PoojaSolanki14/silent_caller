import 'package:flutter/material.dart';

import 'src/home_page.dart';
import 'src/native_bridge.dart';

void main() => runApp(const SilentCallerApp());

/// Used when the device has no wallpaper accent to offer (Android 11 and below).
const _fallbackSeed = Color(0xFF4F46E5);

class SilentCallerApp extends StatefulWidget {
  const SilentCallerApp({super.key});

  @override
  State<SilentCallerApp> createState() => _SilentCallerAppState();
}

class _SilentCallerAppState extends State<SilentCallerApp> {
  Color _seed = _fallbackSeed;

  @override
  void initState() {
    super.initState();
    _loadAccent();
  }

  /// Material You: seed the whole palette from the wallpaper accent so the app
  /// matches the rest of the system on Android 12+.
  Future<void> _loadAccent() async {
    final accent = await NativeBridge.systemAccent();
    if (accent != null && mounted) setState(() => _seed = accent);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Silent Caller',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: const HomePage(),
    );
  }

  ThemeData _theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: scheme.surface,
      cardTheme: CardThemeData(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        margin: EdgeInsets.zero,
      ),
      listTileTheme: const ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: scheme.surface,
        centerTitle: false,
      ),
    );
  }
}

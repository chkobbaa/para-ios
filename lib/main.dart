import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'screens/role_gate.dart';
import 'widgets/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
    throw StateError(
      'Supabase config missing. Provide SUPABASE_URL and SUPABASE_ANON_KEY.',
    );
  }
  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );
  runApp(const MedFinderApp());
}

class MedFinderApp extends StatefulWidget {
  const MedFinderApp({super.key});

  @override
  State<MedFinderApp> createState() => _MedFinderAppState();
}

class _MedFinderAppState extends State<MedFinderApp> {
  ThemeMode _themeMode = ThemeMode.dark; // Default to dark theme

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  // Custom dark navy color scheme
  static const _navyDark = Color(0xFF0A1628);
  static const _navyMid = Color(0xFF152238);
  static const _navyLight = Color(0xFF1E3048);
  static const _tealAccent = Color(0xFF00BCD4);
  static const _tealDark = Color(0xFF00ACC1);
  static const _pinkAccent = Color(0xFFE91E63);

  @override
  Widget build(BuildContext context) {
    final darkColorScheme = ColorScheme.dark(
      primary: _tealAccent,
      onPrimary: Colors.white,
      primaryContainer: _tealDark,
      onPrimaryContainer: Colors.white,
      secondary: _pinkAccent,
      onSecondary: Colors.white,
      surface: _navyMid,
      onSurface: Colors.white,
      surfaceContainerLow: _navyLight,
      surfaceContainerHigh: _navyDark,
      surfaceContainerHighest: const Color(0xFF253550),
      outline: const Color(0xFF3A4A60),
    );

    final lightColorScheme = ColorScheme.fromSeed(
      seedColor: _tealAccent,
      brightness: Brightness.light,
    );

    return ThemeController(
      mode: _themeMode,
      toggle: _toggleTheme,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'MedFinder',
        theme: ThemeData(
          colorScheme: lightColorScheme,
          useMaterial3: true,
          scaffoldBackgroundColor: lightColorScheme.surface,
        ),
        darkTheme: ThemeData(
          colorScheme: darkColorScheme,
          useMaterial3: true,
          scaffoldBackgroundColor: _navyDark,
          appBarTheme: AppBarTheme(
            backgroundColor: _tealAccent,
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          cardTheme: CardThemeData(
            color: _navyMid,
            elevation: 0,
          ),
          dividerTheme: DividerThemeData(
            color: const Color(0xFF2A3A50),
            thickness: 1,
          ),
        ),
        themeMode: _themeMode,
        home: const RoleGate(),
      ),
    );
  }
}


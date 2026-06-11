import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const DisciplineApp());
}

class DisciplineApp extends StatefulWidget {
  const DisciplineApp({super.key});

  @override
  State<DisciplineApp> createState() => _DisciplineAppState();
}

class _DisciplineAppState extends State<DisciplineApp> {
  final ThemeController _ctl = ThemeController.instance;

  @override
  void initState() {
    super.initState();
    _ctl.addListener(_onThemeChange);
  }

  void _onThemeChange() {
    // Update status bar icons to match theme
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: _ctl.isDarkEffective()
            ? Brightness.light
            : Brightness.dark,
      ),
    );
    setState(() {});
  }

  @override
  void dispose() {
    _ctl.removeListener(_onThemeChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Discipline',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _ctl.mode,
      home: const SplashScreen(),
    );
  }
}

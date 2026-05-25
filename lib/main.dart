import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme.dart';
import 'screens/login_screen.dart';
import 'package:firebase_core/firebase_core.dart';

String? _firebaseInitError;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    _firebaseInitError = null;
  } catch (e, st) {
    _firebaseInitError = '$e\n$st';
  }

  runApp(DisciplineApp(firebaseInitError: _firebaseInitError));
}

class DisciplineApp extends StatefulWidget {
  final String? firebaseInitError;

  const DisciplineApp({super.key, this.firebaseInitError});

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
      home: widget.firebaseInitError == null
          ? const LoginScreen()
          : Scaffold(
              appBar: AppBar(title: const Text('Initialization error')),
              body: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Firebase initialization failed.',
                      style: TextStyle(
                        fontSize: AppTextSize.s18,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Text(
                          widget.firebaseInitError ?? '',
                          style: const TextStyle(fontSize: AppTextSize.s12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        try {
                          await Firebase.initializeApp();
                          if (mounted) {
                            setState(() {});
                          }
                        } catch (e) {
                          // ignore: avoid_print
                          print('Re-init failed: $e');
                        }
                      },
                      child: const Text('Retry initialize'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

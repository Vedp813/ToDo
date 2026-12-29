import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/home_widget_service.dart';
import 'services/notification_service.dart';
import 'state/habit_store.dart';
import 'theme/app_theme.dart';
import 'widgets/ambient_canvas.dart';
import 'widgets/to_done_wordmark.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  await HomeWidgetService.instance.init();
  runApp(const DisciplineApp());
}

class DisciplineApp extends StatefulWidget {
  const DisciplineApp({super.key});

  @override
  State<DisciplineApp> createState() => _DisciplineAppState();
}

class _DisciplineAppState extends State<DisciplineApp>
    with WidgetsBindingObserver {
  late final HabitStore _store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store = HabitStore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _store.syncFromHomeWidget();
      _store.refreshReminders();
      _store.scheduleJitteredBackgroundSync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HabitStoreScope(
      store: _store,
      child: AnimatedBuilder(
        animation: _store,
        builder: (context, _) {
          final darkPreset = _store.themePreset.isLight
              ? (_store.pureBlackOled
                  ? TodoThemePreset.pureOled
                  : TodoThemePreset.midnightEmber)
              : _store.themePreset;
          final activeDarkTheme = AppTheme.forPreset(darkPreset);
          final isLightActive = _store.themeMode == ThemeMode.light;

          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness:
                  isLightActive ? Brightness.dark : Brightness.light,
              statusBarBrightness:
                  isLightActive ? Brightness.light : Brightness.dark,
            ),
          );

          return MaterialApp(
            title: 'To-Done',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: activeDarkTheme,
            themeMode: _store.themeMode,
            home: !_store.isInitialized
                ? const _BootSplash()
                : (_store.hasCompletedOnboarding
                    ? const MainShell()
                    : const OnboardingScreen()),
          );
        },
      ),
    );
  }
}

class _BootSplash extends StatelessWidget {
  const _BootSplash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: AmbientCanvas(
        child: Center(
          child: ToDoneWordmark(fontSize: 28),
        ),
      ),
    );
  }
}

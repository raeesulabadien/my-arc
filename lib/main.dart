import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'screens/app_shell.dart';
import 'services/local_store.dart';
import 'services/notification_service.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Clean edge-to-edge display for Android notch & punch-hole screens
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await NotificationService.init();

  final store = LocalStore();
  final appState = AppState(store);
  await appState.init();

  runApp(
    ChangeNotifierProvider.value(
      value: appState,
      child: const MyArcApp(),
    ),
  );
}

class MyArcApp extends StatelessWidget {
  const MyArcApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themePreset =
        context.select<AppState, ArcThemePreset>((s) => s.themePreset);
    final accentPreset =
        context.select<AppState, ArcAccentPreset>((s) => s.accentPreset);
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final isDark = themePreset == ArcThemePreset.dark ||
        themePreset == ArcThemePreset.oled ||
        (themePreset == ArcThemePreset.system && platformDark);
    final isOled = themePreset == ArcThemePreset.oled;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
      child: MaterialApp(
        title: 'My Arc',
        debugShowCheckedModeBanner: false,
        theme: ArcTheme.light(accent: accentPreset),
        darkTheme: ArcTheme.dark(accent: accentPreset, oled: isOled),
        themeMode: switch (themePreset) {
          ArcThemePreset.light => ThemeMode.light,
          ArcThemePreset.dark || ArcThemePreset.oled => ThemeMode.dark,
          ArcThemePreset.system => ThemeMode.system,
        },
        home: const AppShell(),
      ),
    );
  }
}

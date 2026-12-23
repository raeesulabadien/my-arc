import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'screens/app_shell.dart';
import 'services/local_store.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Clean edge-to-edge display for Android notch & punch-hole screens
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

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
    final themeMode = context.select<AppState, ThemeMode>((s) => s.themeMode);
    final isDark = themeMode == ThemeMode.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
      child: MaterialApp(
        title: 'My Arc',
        debugShowCheckedModeBanner: false,
        themeMode: themeMode,
        theme: ArcTheme.light(),
        darkTheme: ArcTheme.dark(),
        home: const AppShell(),
      ),
    );
  }
}

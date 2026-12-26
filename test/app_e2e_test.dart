import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_arc/main.dart';
import 'package:my_arc/services/local_store.dart';
import 'package:my_arc/services/sound_service.dart';
import 'package:my_arc/state/app_state.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    SoundService.enabled = false;
  });

  Future<AppState> pumpMyArc(
    WidgetTester tester, {
    required Size size,
    EdgeInsets padding = EdgeInsets.zero,
    bool? forceShowOnboarding,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = LocalStore();
    final state = AppState(store);
    await state.init(forceShowOnboarding: forceShowOnboarding);

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: size, padding: padding),
        child: ChangeNotifierProvider.value(
          value: state,
          child: const MyArcApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return state;
  }

  testWidgets('Desktop (1280x800): Full click-through across Tasks+Habits, Notes, Calendar, Focus, Widget Hub & Settings',
      (tester) async {
    final state = await pumpMyArc(tester, size: const Size(1280, 800));

    // 1. Unified Tasks tab renders cleanly
    expect(find.text('DAILY HIGHLIGHTS'), findsOneWidget);
    expect(find.text('PDC Class'), findsOneWidget);

    // Filter by Study shows dedicated Study Workspace Banner & preserves Daily Arc %
    final initialArc = state.todayArcProgress;
    await tester.tap(find.text('Study').first);
    await tester.pumpAndSettle();
    expect(find.text('Study Workspace'), findsOneWidget);
    expect(state.todayArcProgress, initialArc);
    await tester.tap(find.text('All').first);
    await tester.pumpAndSettle();

    // Open Quick-Add, type a priority task, submit
    await tester.tap(find.byTooltip('Quick Add (Ctrl+K)'));
    await tester.pumpAndSettle();
    expect(find.text('Add your task...'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Audit test task tomorrow 4pm p1 #work');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(
      state.activeTasks.any((t) => t.title == 'Audit test task' && t.priority == 1),
      isTrue,
    );

    // Switch to integrated Habits scope inside Unified Tasks hub
    await tester.tap(find.text('Habits'));
    await tester.pumpAndSettle();
    expect(find.text('Habits & Deen'), findsOneWidget);
    await tester.ensureVisible(find.text('+ Rubah (¼)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Rubah (¼)'));
    await tester.pumpAndSettle();
    expect(state.habitAllTimeTotal('habit_quran'), 0.25);

    // 2. Notes & Web Catcher tab
    await tester.tap(find.text('Notes').first);
    await tester.pumpAndSettle();
    expect(find.text('THOUGHT CATCHER & CLIPS'), findsOneWidget);
    expect(find.text('Ideas & Readwise Captures'), findsOneWidget);

    // 3. Calendar tab: Month -> Week -> Day views render with zero overflow
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Month'), findsOneWidget);
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('TIMELINE'), findsOneWidget);

    // 4. Focus tab: selecting 25m Pomodoro does NOT auto-start; 5m finish offers Extend to 25m
    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('25m Pomodoro'));
    await tester.pumpAndSettle();
    expect(state.isFocusRunning, isFalse);
    expect(find.text('25:00'), findsOneWidget);

    await tester.tap(find.text('5m Start'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(state.isFocusRunning, isTrue);
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Extend to 25m (+20m left)'), findsOneWidget);

    // 5. Widget Companion Hub opens and returns cleanly
    await tester.tap(find.byTooltip('Widget Hub (Ctrl+Shift+M)'));
    await tester.pumpAndSettle();
    expect(find.text('My Arc • Widget Hub'), findsOneWidget);
    await tester.tap(find.text('Full App'));
    await tester.pumpAndSettle();

    // 6. Settings tab: toggle Light Mode & Battery Saving Mode
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Battery Saving Mode'), findsOneWidget);
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(state.themeMode, ThemeMode.light);
    await tester.ensureVisible(find.text('Battery Saving Mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Battery Saving Mode'));
    await tester.pumpAndSettle();
    expect(state.batterySavingMode, isTrue);
  });

  testWidgets(
      'Mobile Android Notch (390x844 + top camera cutout): Zero overflow across all 5 tabs',
      (tester) async {
    await pumpMyArc(
      tester,
      size: const Size(390, 844),
      padding: const EdgeInsets.only(top: 44, bottom: 28),
    );

    // Tasks + integrated Habits scope
    expect(find.text('My Arc'), findsOneWidget);
    await tester.tap(find.text('Habits'));
    await tester.pumpAndSettle();
    expect(find.text('Habits & Deen'), findsOneWidget);

    // Notes tab
    await tester.tap(find.text('Notes'));
    await tester.pumpAndSettle();
    expect(find.text('THOUGHT CATCHER & CLIPS'), findsOneWidget);

    // Calendar (Month, Week, Day)
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();

    // Focus
    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);

    // Journal
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    expect(find.text('Lock Your Journal'), findsOneWidget);
  });

  testWidgets(
      'First-run Welcome -> 3 Motivational Quote Screens -> 5-Step App Tour completes cleanly',
      (tester) async {
    final state = await pumpMyArc(
      tester,
      size: const Size(412, 892),
      forceShowOnboarding: true,
    );

    expect(find.text('Welcome to My Arc'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Raees');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // 3 Motivational Quote screens
    expect(find.text('MOMENTUM • 1 / 3'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('RHYTHM • 2 / 3'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('CLARITY • 3 / 3'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // 5 Interactive App Tour screens
    for (var i = 1; i <= 5; i++) {
      expect(find.text('APP TOUR • $i / 5'), findsOneWidget);
      await tester.tap(find.text(i == 5 ? 'Start My Arc' : 'Next'));
      await tester.pumpAndSettle();
    }

    expect(state.showOnboardingFlow, isFalse);
    expect(state.onboardingCompleted, isTrue);
    expect(state.userName, 'Raees');
    expect(find.text('DAILY HIGHLIGHTS'), findsOneWidget);
  });
}

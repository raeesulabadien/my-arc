import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_arc/main.dart';
import 'package:my_arc/services/local_store.dart';
import 'package:my_arc/services/nlp_parser.dart';
import 'package:my_arc/services/sound_service.dart';
import 'package:my_arc/state/app_state.dart';
import 'package:my_arc/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    SoundService.enabled = false;
    SoundService.testSilentOverride = true;
    WidgetController.hitTestWarningShouldBeFatal = true;
  });

  tearDown(() {
    WidgetController.hitTestWarningShouldBeFatal = false;
  });

  Future<AppState> pumpMyArc(
    WidgetTester tester, {
    required Size size,
    EdgeInsets padding = EdgeInsets.zero,
    TextScaler textScaler = TextScaler.noScaling,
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
        data: MediaQueryData(
          size: size,
          padding: padding,
          textScaler: textScaler,
        ),
        child: ChangeNotifierProvider.value(
          value: state,
          child: const MyArcApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return state;
  }

  testWidgets(
      'Desktop (1280x800): Realistic end-to-end journey across Today, Tasks (Inbox/Upcoming/Projects), Calendar, Notes, Habits, Focus, Journal & Settings',
      (tester) async {
    final state = await pumpMyArc(tester, size: const Size(1280, 800));

    // 1. Today shows clean intro task & sample event above the fold
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.textContaining('Sample Event'), findsOneWidget);

    // Quick Add from Today defaults sensibly to Today!
    await tester.tap(find.byTooltip('Quick Add (Ctrl+K)'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Review sprint plan #work');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(
      state.todayDueTasks.any((t) => t.title == 'Review sprint plan'),
      isTrue,
    );

    // Quick Add with explicit tomorrow + priority lands in Upcoming
    await tester.tap(find.byTooltip('Quick Add (Ctrl+K)'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'Audit test task tomorrow 4pm p1 #work',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(
      state.upcomingTasks
          .any((t) => t.title == 'Audit test task' && t.priority == 1),
      isTrue,
    );

    // Complete & Undo a task on Today
    await tester.tap(find.bySemanticsLabel('Complete Review sprint plan'));
    await tester.pumpAndSettle();
    expect(
      state.todayDueTasks.any((t) => t.title == 'Review sprint plan'),
      isFalse,
    );
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(
      state.todayDueTasks.any((t) => t.title == 'Review sprint plan'),
      isTrue,
    );

    // Edit a task via detail sheet
    await tester.tap(find.text('Review sprint plan'));
    await tester.pumpAndSettle();
    expect(find.text('Start 5m Focus'), findsOneWidget);
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    // 2. Tasks hub: Inbox -> Quick Add from Inbox defaults to Inbox -> Upcoming -> Projects -> Work Workspace
    await tester.tap(find.text('Tasks').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quick Add (Ctrl+K)'));
    await tester.pumpAndSettle();
    expect(find.text('Inbox'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'Draft Q3 roadmap #work');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(state.inboxTasks.any((t) => t.title == 'Draft Q3 roadmap'), isTrue);
    expect(find.text('Draft Q3 roadmap'), findsOneWidget);

    await tester.tap(find.text('Upcoming'));
    await tester.pumpAndSettle();
    expect(find.text('Audit test task'), findsOneWidget);
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work').last);
    await tester.pumpAndSettle();
    expect(find.text('Work Workspace'), findsOneWidget);

    // 3. Calendar: Side-by-side Month + Selected Day agenda above the fold, switch dates & views
    await tester.tap(find.text('Calendar').first);
    await tester.pumpAndSettle();
    expect(find.text('Month'), findsOneWidget);
    expect(find.textContaining('Sample Event'), findsOneWidget);
    // Switch to next day via Day view -> Next -> verify date changes -> back to Today
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('TIMELINE'), findsOneWidget);
    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Audit test task'), findsOneWidget);
    await tester.tap(find.text('Today').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();

    // 4. Notes: Create, Save, and Reopen a plain-text note in full-screen editor
    await tester.tap(find.text('Notes').first);
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Notes'), findsOneWidget);
    await tester.tap(find.text('New Note'));
    await tester.pumpAndSettle();
    final noteFields = find.byType(TextField);
    await tester.enterText(noteFields.at(0), 'Architecture Notes');
    await tester.enterText(noteFields.at(1), 'Clarity beats clutter.');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      state.allActiveNotesUnfiltered.any((n) => n.title == 'Architecture Notes'),
      isTrue,
    );
    await tester.scrollUntilVisible(
      find.text('Architecture Notes'),
      250,
      scrollable: find.descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Architecture Notes'), findsOneWidget);
    await tester.tap(find.text('Architecture Notes'));
    await tester.pumpAndSettle();
    expect(find.text('Clarity beats clutter.'), findsOneWidget);
    await tester.tap(find.byTooltip('Save & Back'));
    await tester.pumpAndSettle();

    // 5. Habits & Deen via Desktop sidebar (minimal single-tap habit logging)
    await tester.tap(find.text('Habits & Deen').first);
    await tester.pumpAndSettle();
    expect(find.text('Daily Check-in'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Log Daily Check-in'));
    await tester.pumpAndSettle();
    expect(state.habitAllTimeTotal('intro_habit_checkin'), 1);

    // 6. Focus: selecting 25m Pomodoro does NOT auto-start; 5m finish offers Extend to 25m
    await tester.tap(find.text('Focus').first);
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

    // 7. Journal: Setup synthetic encrypted vault, write full-screen entry, reopen it
    await tester.tap(find.text('Journal').first);
    await tester.pumpAndSettle();
    expect(find.text('Lock Your Journal'), findsOneWidget);
    await tester.runAsync(() => state.setupJournalVault('synthetic-vault-pass'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Write'));
    await tester.pumpAndSettle();
    final jFields = find.byType(TextField);
    await tester.enterText(jFields.at(0), 'Quiet Evening Entry');
    await tester.enterText(jFields.at(1), 'Focused and grateful today.');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Quiet Evening Entry'), findsOneWidget);
    await tester.tap(find.text('Quiet Evening Entry'));
    await tester.pumpAndSettle();
    expect(find.text('Focused and grateful today.'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to Entries'));
    await tester.pumpAndSettle();

    // 8. Hierarchical Settings: Theme -> Light + Teal accent, General -> Battery Saving Mode
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(state.themeMode, ThemeMode.light);
    await tester.tap(find.text('Teal'));
    await tester.pumpAndSettle();
    expect(state.accentPreset, ArcAccentPreset.teal);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('General'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Battery Saving Mode'));
    await tester.pumpAndSettle();
    expect(state.batterySavingMode, isTrue);
  });

  testWidgets(
      'Phone Android Notch (390x844 + cutout): Today, Tasks, Calendar, Notes, More & Back navigation with FAB clearance and fatal hit-test checks',
      (tester) async {
    final state = await pumpMyArc(
      tester,
      size: const Size(390, 844),
      padding: const EdgeInsets.only(top: 44, bottom: 28),
    );

    // Verify exact 5 phone destinations in NavigationBar
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.descendant(of: find.byType(NavigationBar), matching: find.text('Today')), findsOneWidget);
    expect(find.descendant(of: find.byType(NavigationBar), matching: find.text('Tasks')), findsOneWidget);
    expect(find.descendant(of: find.byType(NavigationBar), matching: find.text('Calendar')), findsOneWidget);
    expect(find.descendant(of: find.byType(NavigationBar), matching: find.text('Notes')), findsOneWidget);
    expect(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')), findsOneWidget);

    // Verify Habits & Deen Open action does not overlap the bottom-right FAB
    // and is tappable in both Dark and Light themes at 390x844
    Future<void> verifyHabitsOpenClearOfFab() async {
      await tester.ensureVisible(find.text('Open'));
      await tester.pumpAndSettle();
      final openRect = tester.getRect(find.text('Open'));
      final fabRect = tester.getRect(find.byType(FloatingActionButton));
      expect(openRect.overlaps(fabRect), isFalse);
      expect(openRect.right, lessThan(fabRect.left));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(state.destination, AppDestination.habits);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(state.destination, AppDestination.today);
    }

    await verifyHabitsOpenClearOfFab();
    await state.setThemePreset(ArcThemePreset.light);
    await tester.pumpAndSettle();
    await verifyHabitsOpenClearOfFab();
    await state.setThemePreset(ArcThemePreset.dark);
    await tester.pumpAndSettle();

    // Verify Today preserves scroll position when navigating to Calendar and back
    // (seed 3 extra tasks so Today has scrollable height)
    final today = DateTime.now();
    for (var i = 1; i <= 3; i++) {
      await state.addTaskFromParsed(
        NlpTaskParser.parse('Focus item $i #personal'),
        defaultDueDate: DateTime(today.year, today.month, today.day),
      );
    }
    await tester.pumpAndSettle();
    final todayList = find.byType(ListView).first;
    await tester.drag(todayList, const Offset(0, -140));
    await tester.pumpAndSettle();
    final scrolledOffset = tester
        .state<ScrollableState>(find.descendant(
            of: todayList, matching: find.byType(Scrollable)))
        .position
        .pixels;
    expect(scrolledOffset, greaterThan(40));
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Calendar')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Today')));
    await tester.pumpAndSettle();
    final restoredOffset = tester
        .state<ScrollableState>(find.descendant(
            of: find.byType(ListView).first, matching: find.byType(Scrollable)))
        .position
        .pixels;
    expect(restoredOffset, closeTo(scrolledOffset, 1.0));

    // Today: open task details clear of FAB, close cleanly
    await tester.tap(find.text('Focus item 1'));
    await tester.pumpAndSettle();
    expect(find.text('Save Changes'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    // Shortcut to Habits & Deen from Today + log Daily Check-in + Back returns cleanly
    await tester.ensureVisible(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Daily Check-in'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Log Daily Check-in'));
    await tester.pumpAndSettle();
    expect(state.habitAllTimeTotal('intro_habit_checkin'), 1);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(state.destination, AppDestination.today);

    // Tasks tab (Inbox has intro inbox task, Projects shows Study)
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Tasks')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Inbox'), findsWidgets);
    await tester.ensureVisible(find.text('Projects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    expect(find.text('Study'), findsOneWidget);

    // Calendar tab
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Calendar')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();

    // Notes tab: scroll card clear of FAB & open Note Actions popup menu
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Notes')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Note Actions'));
    await tester.pumpAndSettle();
    expect(find.text('Convert to Task'), findsOneWidget);
    await tester.tapAt(const Offset(20, 120));
    await tester.pumpAndSettle();

    // More tab: navigate to Focus, Journal, and Settings with Back arrow
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    expect(find.text('Lock Your Journal'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Personalization'), findsOneWidget);
  });

  testWidgets(
      'Narrow Phone (360x740) + Large Text Scaling (1.4x) + Very Long Titles: Zero overflows',
      (tester) async {
    final state = await pumpMyArc(
      tester,
      size: const Size(360, 740),
      padding: const EdgeInsets.only(top: 36, bottom: 20),
      textScaler: const TextScaler.linear(1.4),
    );

    // Seed long title & overdue item on synthetic fixture
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    await state.addTaskFromParsed(
      NlpTaskParser.parse(
        'Prepare comprehensive parallel distributed computing distributed consensus architecture summary slides for seminar p1 #study',
      ),
      defaultDueDate: DateTime(yesterday.year, yesterday.month, yesterday.day),
    );
    await tester.pumpAndSettle();
    expect(find.text('OVERDUE'), findsOneWidget);

    // Switch through Tasks, Calendar, Notes, More under 1.4x text scale
    for (final label in const ['Tasks', 'Calendar', 'Notes', 'More']) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
      'Full-Screen Welcome -> 3 Motivational Quote Screens -> 5-Step App Tour completes cleanly',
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

    for (final badge in const [
      'MOMENTUM • 1 / 3',
      'RHYTHM • 2 / 3',
      'CLARITY • 3 / 3',
    ]) {
      expect(find.text(badge), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }

    for (var i = 1; i <= 5; i++) {
      expect(find.text('APP TOUR • $i / 5'), findsOneWidget);
      await tester.tap(find.text(i == 5 ? 'Start My Arc' : 'Next'));
      await tester.pumpAndSettle();
    }

    expect(state.showOnboardingFlow, isFalse);
    expect(state.onboardingCompleted, isTrue);
    expect(state.userName, 'Raees');
    expect(find.text('TODAY'), findsOneWidget);
  });
}

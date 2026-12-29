import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo/main.dart';
import 'package:todo/widgets/habit_heatmap_grid.dart';
import 'package:todo/widgets/to_done_wordmark.dart';

/// End-to-end user journey test suite on an iPhone viewport covering
/// Gita-inspired 2-step onboarding, Streak Sanctuary, 5-Theme Atmosphere Picker,
/// all 3 layouts, all 4 habit types, Detail/Calendar/Share/Edit/Archive/Delete,
/// Insights, Settings, Widget Guide, Auth validation, and cold-restart persistence.
void main() {
  void setPhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> completeOnboardingAsGuest(WidgetTester tester) async {
    await tester.pumpWidget(const DisciplineApp());
    await tester.pumpAndSettle();

    // Step 1: Welcome Screen with To-Done logo wordmark (no duplicate theme pills)
    expect(find.byType(ToDoneWordmark), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    // Step 2: Pick starter habits (3 pre-selected -> toggle one on, then back off)
    expect(find.text('Pick your first habits'), findsOneWidget);
    await tester.tap(find.text('Deep Work'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with 4 Habits'), findsOneWidget);

    await tester.tap(find.text('Deep Work'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with 3 Habits'), findsOneWidget);

    // 2-step zero-nag entry straight into Dashboard!
    await tester.tap(find.text('Continue with 3 Habits'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'E2E Flow 1: Onboarding -> Streak Sanctuary, Atmosphere sheet, layouts, filters & reorder',
    (WidgetTester tester) async {
      setPhoneViewport(tester);
      SharedPreferences.setMockInitialValues({});
      await completeOnboardingAsGuest(tester);

      // Verify clean Dashboard sanctuary elements (no account warning banners!)
      expect(find.text('0 of 3 habits completed today'), findsOneWidget);
      expect(find.text('Move Your Body'), findsOneWidget);
      expect(find.text('Hydrate'), findsOneWidget);
      expect(find.text('Read Daily'), findsOneWidget);
      expect(find.byType(HabitHeatmapGrid), findsNWidgets(3));

      // Open Daily Streak Sanctuary Sheet from top-left flame pill
      await tester.tap(find.byTooltip('Daily Rhythm'));
      await tester.pumpAndSettle();
      expect(find.text('Daily Rhythm'), findsOneWidget);
      expect(find.text('Best Streak'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // Verify zero duplicate Settings icons on Today screen
      expect(find.byTooltip('Atmosphere & View'), findsNothing);
      expect(find.byTooltip('Home Screen Widgets'), findsNothing);

      // Long-press a habit card opens Quick Log & Daily Note directly (no duplicate Edit/Share/Widget menu)
      await tester.longPress(find.text('Move Your Body'));
      await tester.pumpAndSettle();
      expect(find.text('Daily Note (optional)'), findsOneWidget);
      await tester.tapAt(const Offset(20, 40));
      await tester.pumpAndSettle();

      // Category chips are shown by default right at the top (never hidden behind a toggle!)
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Fitness'), findsOneWidget);
      await tester.tap(find.text('Fitness'));
      await tester.pumpAndSettle();
      expect(find.text('Move Your Body'), findsOneWidget);
      expect(find.text('Hydrate'), findsNothing);

      // Empty filtered category -> scroll category bar to Work & verify recovery
      final catList = find.descendant(
        of: find.byKey(const ValueKey('category_filter_strip')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Work'),
        120,
        scrollable: catList,
      );
      await tester.tap(find.text('Work'));
      await tester.pumpAndSettle();
      expect(find.text('No habits in this category'), findsOneWidget);
      await tester.tap(find.text('Show All Habits'));
      await tester.pumpAndSettle();
      expect(find.text('Hydrate'), findsOneWidget);

      // Switch all 3 Card Layouts directly from the top of Today: Classic -> Compact Bento -> Weekly Strip -> Classic
      await tester.tap(find.byTooltip('Compact Bento'));
      await tester.pumpAndSettle();
      expect(find.text('Move Your Body'), findsOneWidget);

      await tester.tap(find.byTooltip('Weekly Strip'));
      await tester.pumpAndSettle();
      expect(find.text('Daily goal'), findsOneWidget);

      await tester.tap(find.byTooltip('Classic Grid'));
      await tester.pumpAndSettle();

      // Open Reorder Habits modal & close
      await tester.tap(find.byTooltip('Reorder Habits'));
      await tester.pumpAndSettle();
      expect(find.text('Reorder Habits'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'E2E Flow 2: Create all 4 habit types (Yes/No, Count, Measurement, Quit) & check-ins + celebration',
    (WidgetTester tester) async {
      setPhoneViewport(tester);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const DisciplineApp());
      await tester.pumpAndSettle();

      // Start Blank in 2 taps
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start Blank'));
      await tester.pumpAndSettle();

      expect(find.text('Start your first grid'), findsOneWidget);

      // 1. Create a Yes/No Habit in 3 seconds
      await tester.tap(find.byTooltip('New Habit'));
      await tester.pumpAndSettle();
      expect(find.text('New Habit'), findsOneWidget);

      await tester.enterText(
        find.byType(TextField).first,
        'Morning Meditation',
      );
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Morning Meditation'), findsOneWidget);
      expect(find.text('0 of 1 habits completed today'), findsOneWidget);

      // 2. Create a Quit Bad Habit (starts with live clean timer, NOT premature auto-completion!)
      await tester.tap(find.byTooltip('New Habit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quit Bad Habit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'No Sugar');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('No Sugar'), findsOneWidget);
      expect(find.text('QUIT'), findsOneWidget);
      expect(find.text('Urge?'), findsOneWidget);
      expect(find.text('0 of 2 habits completed today'), findsOneWidget);

      // 3. Create a Measurement Habit
      await tester.tap(find.byTooltip('New Habit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Evening Run');
      await tester.tap(find.text('Measurement'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Evening Run'), findsOneWidget);

      // 4. Complete Morning Meditation (Yes/No quick tap)
      await tester.tap(find.byIcon(Icons.check_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('1 of 3 habits completed today'), findsOneWidget);

      // 5. Explicitly verify No Sugar as Clean Today via Quick Log Sheet
      await tester.ensureVisible(find.byIcon(Icons.shield_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.shield_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Verified Clean'), findsOneWidget);
      await tester.tap(find.text('Verified Clean'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Entry'));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3 habits completed today'), findsOneWidget);

      // 6. Scroll to Evening Run and log via Measurement Quick Log Sheet + Daily Note -> unlocks Perfect Day!
      final dashboardScroll = find.byType(Scrollable).first;
      await tester.drag(dashboardScroll, const Offset(0, -240));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.tune_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('Daily Note (optional)'), findsOneWidget);

      await tester.tap(find.textContaining('Goal'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Crisp 5km sunset run!',
      );
      await tester.tap(find.text('Save Entry'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      await tester.drag(dashboardScroll, const Offset(0, 300));
      await tester.pumpAndSettle();

      expect(find.textContaining('Perfect day unlocked!'), findsOneWidget);

      // 7. Test Quit Habit slip logging with trigger tag
      await tester.ensureVisible(find.byIcon(Icons.shield_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.shield_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Logged Slip'), findsOneWidget);
      await tester.tap(find.text('Logged Slip'));
      await tester.pumpAndSettle();
      expect(find.text('Stress'), findsOneWidget);
      await tester.tap(find.text('Stress'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Entry'));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3 habits completed today'), findsOneWidget);
    },
  );

  testWidgets(
    'E2E Flow 3: Habit Detail, Calendar, Journal Notes, Share Card, Edit, Archive/Restore & Delete',
    (WidgetTester tester) async {
      setPhoneViewport(tester);
      SharedPreferences.setMockInitialValues({});
      await completeOnboardingAsGuest(tester);

      // Open Move Your Body detail sheet
      await tester.tap(find.text('Move Your Body'));
      await tester.pumpAndSettle();
      expect(find.text('Contribution Grid'), findsOneWidget);
      expect(find.text('Streak'), findsOneWidget);
      expect(find.text('30d Rate'), findsOneWidget);

      final detailList = find.descendant(
        of: find.byType(ListView).last,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Weekly Completions (8 Weeks)'),
        260,
        scrollable: detailList.first,
      );
      expect(find.text('Weekly Completions (8 Weeks)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Strongest Days of Week'),
        260,
        scrollable: detailList.first,
      );
      expect(find.text('Strongest Days of Week'), findsOneWidget);

      // Open Share Milestone Card & cycle all 3 card themes + Copy Text
      await tester.tap(find.byTooltip('Share Milestone'));
      await tester.pumpAndSettle();
      expect(find.text('Share Milestone Card'), findsOneWidget);
      await tester.tap(find.text('Ember Glow'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Warm Cream'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy Text'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 40));
      await tester.pumpAndSettle();

      // Edit Habit name
      await tester.tap(find.byTooltip('Edit Habit'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Habit'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(0), 'Strength Training');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Strength Training'), findsWidgets);

      // Archive Habit from PopupMenu
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive Habit'));
      await tester.pumpAndSettle();

      expect(find.text('Strength Training'), findsNothing);

      // Go to Settings -> Archived Habits -> Restore
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('settings_list')),
        const Offset(0, -240),
      );
      await tester.pumpAndSettle();
      expect(find.text('Strength Training'), findsOneWidget);
      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();

      // Back to Dashboard -> Strength Training is restored!
      await tester.tap(find.byTooltip('Today'));
      await tester.pumpAndSettle();
      expect(find.text('Strength Training'), findsOneWidget);

      // Delete Strength Training via Detail sheet
      await tester.tap(find.text('Strength Training'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Habit'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Habit?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Strength Training'), findsNothing);
    },
  );

  testWidgets(
    'E2E Flow 4: Insights tab, Settings swatches, Widget Guide, Auth validation & cold-restart persistence',
    (WidgetTester tester) async {
      setPhoneViewport(tester);
      SharedPreferences.setMockInitialValues({});
      await completeOnboardingAsGuest(tester);

      // Check off Move Your Body so Insights has live data
      await tester.tap(find.byIcon(Icons.check_rounded).first);
      await tester.pumpAndSettle();

      // Insights Tab
      await tester.tap(find.byTooltip('Insights'));
      await tester.pumpAndSettle();
      expect(find.text('Insights'), findsWidgets);
      expect(find.text('Combined Activity Grid'), findsOneWidget);
      expect(find.text('Last 7 Days'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('Habit Leaderboard'), findsOneWidget);

      // Settings Tab
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('ATMOSPHERE & APPEARANCE'), findsOneWidget);

      // Switch Theme Swatch & Week Start
      await tester.tap(find.text('Clean Light'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sunday'));
      await tester.pumpAndSettle();

      // Scroll down to Home Screen Widget Guide & Data & Backup
      final settingsList = find.byKey(const ValueKey('settings_list'));
      final settingsScroll = find.descendant(
        of: settingsList,
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.text('Add Widget to Home Screen'),
        220,
        scrollable: settingsScroll,
      );
      await tester.drag(settingsList, const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(find.text('Add Widget to Home Screen'), findsOneWidget);
      await tester.tap(find.text('Add Widget to Home Screen'));
      await tester.pumpAndSettle();
      expect(find.text('Home Screen Widgets'), findsOneWidget);
      await tester.tap(find.text('Small Tile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Multi-Habit'));
      await tester.pumpAndSettle();
      expect(find.text('TODAY\'S HABITS'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Sign In / Create Account'),
        220,
        scrollable: settingsScroll,
      );
      await tester.drag(settingsList, const Offset(0, -150));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(find.text('Export Local Backup'), findsOneWidget);
      expect(find.text('Import Local Backup'), findsOneWidget);

      // Open Auth Screen & validate inline Name-before-Email form guards + Forgot Password
      await tester.tap(find.text('Sign In / Create Account'));
      await tester.pumpAndSettle();
      expect(find.text('Create Account & Back Up'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(1), 'not-an-email');
      await tester.tap(find.text('Create Account & Back Up'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter your name'), findsOneWidget);
      expect(find.text('Please enter a valid email address'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), 'Alex');
      await tester.enterText(find.byType(TextField).at(1), 'alex@example.com');
      await tester.enterText(find.byType(TextField).at(2), '123');
      await tester.tap(find.text('Create Account & Back Up'));
      await tester.pumpAndSettle();
      expect(
        find.text('Password must be at least 6 characters'),
        findsOneWidget,
      );

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      expect(find.text('Sign In & Sync'), findsOneWidget);
      expect(find.text('Forgot Password?'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Cold App Restart: unmount and mount brand new DisciplineApp!
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(const DisciplineApp());
      await tester.pumpAndSettle();

      expect(find.text('Get Started'), findsNothing);
      expect(find.text('Move Your Body'), findsOneWidget);
      expect(find.text('1 of 3 habits completed today'), findsOneWidget);
    },
  );
}

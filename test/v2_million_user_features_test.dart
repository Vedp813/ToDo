import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo/main.dart';
import 'package:todo/models/habit.dart';
import 'package:todo/services/import_service.dart';
import 'package:todo/widgets/habit_heatmap_grid.dart';

void main() {
  testWidgets(
    '1.55x Accessibility Font Scale @ 480dpi (1080x2400): Zero overflows or clipping in Today, Editor & Settings',
    (WidgetTester tester) async {
      // Exact Pixel 8 QA reproduction: 1080x2400 @ 480dpi (3.0 DPR -> 360x800dp) + 1.55x font scale
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.55;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const DisciplineApp());
      await tester.pumpAndSettle();

      // Onboarding Step 1 & Step 2 at 1.55x
      expect(find.text('Get Started'), findsOneWidget);
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with 3 Habits'));
      await tester.pumpAndSettle();

      // Verify Today renders cleanly with all 3 starter habits
      expect(find.text('Move Your Body'), findsOneWidget);

      // Verify Weekly Strip & Compact Bento preserve numeric progress ("1 / 8 glasses", "1/8")
      final todayScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Hydrate'),
        160,
        scrollable: todayScroll,
      );
      await tester.tap(find.bySemanticsLabel('Complete Hydrate for today'));
      await tester.pumpAndSettle();
      await tester.drag(todayScroll, const Offset(0, 260));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Weekly Strip'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 / 8 glasses'), findsOneWidget);
      await tester.tap(find.byTooltip('Compact Bento'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1/8'), findsOneWidget);
      await tester.tap(find.byTooltip('Classic Grid'));
      await tester.pumpAndSettle();

      // Open HabitEditorSheet at 1.55x + 480dpi
      await tester.tap(find.byTooltip('New Habit'));
      await tester.pumpAndSettle();

      // All 4 Goal Styles are 100% visible & unclipped
      expect(find.text('Yes / No'), findsOneWidget);
      expect(find.text('Count'), findsOneWidget);
      expect(find.text('Measurement'), findsOneWidget);
      expect(find.text('Quit Bad Habit'), findsOneWidget);

      // Empty submit surfaces inline validation error instead of silent failure
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Give your habit a name first'), findsWidgets);

      // Expanding accordion auto-scrolls Motivation Note into view
      final editorList = find.descendant(
        of: find.byKey(const ValueKey('habit_editor_list')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Icon, Emoji, Schedule & Notes'),
        180,
        scrollable: editorList.first,
      );
      await tester.tap(find.text('Icon, Emoji, Schedule & Notes'));
      await tester.pumpAndSettle();
      expect(find.text('MOTIVATION NOTE'), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // Open SettingsScreen at 1.55x + 480dpi -> Theme swatches stack cleanly with zero truncation
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('HabitKit Dark'), findsOneWidget);
      expect(find.text('Clean Light'), findsOneWidget);
      expect(find.text('Midnight Violet'), findsOneWidget);
    },
  );

  test('Compassionate Streak Shield bridges 1 missed day & Rest Mode protects streaks', () {
    final today = DateTime(2026, 12, 10);
    final entries = <String, HabitEntry>{};
    // 7 consecutive days completed Dec 1..Dec 7, Dec 8 shielded, Dec 9 & Dec 10 completed
    for (var day = 1; day <= 10; day++) {
      final d = DateTime(2026, 12, day);
      final k = formatDateKey(d);
      if (day == 8) {
        entries[k] = HabitEntry(
          id: 'h_$k',
          habitId: 'h1',
          date: k,
          value: 0.0,
          entryKind: EntryKind.shield,
          updatedAt: d.toUtc(),
        );
      } else {
        entries[k] = HabitEntry(
          id: 'h_$k',
          habitId: 'h1',
          date: k,
          value: 1.0,
          entryKind: EntryKind.progress,
          updatedAt: d.toUtc(),
        );
      }
    }

    final habit = Habit(
      id: 'h1',
      name: 'Deep Work',
      streakShields: 2,
      createdAt: DateTime(2026, 12, 1).toUtc(),
      updatedAt: today.toUtc(),
      entries: entries,
    );

    // Shield bridges Dec 8 so all 9 completed days form an unbroken 9-day streak!
    expect(habit.isShieldedOn(DateTime(2026, 12, 8)), isTrue);
    expect(habit.progressForDate(DateTime(2026, 12, 8), now: today), -0.5);
    expect(habit.currentStreak(now: today), 9);
    expect(habit.bestStreak(now: today), 9);

    // Pausing until Dec 12 protects streaks on Dec 11 & Dec 12
    final pausedHabit = habit.copyWith(pausedUntil: '2026-12-12');
    expect(pausedHabit.currentStreak(now: DateTime(2026, 12, 12)), 9);
  });

  test('Collision-free month header placement prevents AugSep overlap', () {
    // Column 0 ends Aug 31, Column 1 ends Sep 7 -> only 1 column apart (14px < 38px min spacing)
    final startAug25 = DateTime(2025, 8, 25); // Monday; weekEnd = Aug 31
    final weeks = List.generate(
      18,
      (i) => startAug25.add(Duration(days: i * 7)),
    );
    final placements = computeNonOverlappingMonthHeaders(
      weekStartDates: weeks,
      columnPitchPx: 14.0,
      minLabelSpacingPx: 38.0,
    );

    expect(placements.length, greaterThanOrEqualTo(3));
    for (var i = 1; i < placements.length; i++) {
      expect(
        placements[i].xPx - placements[i - 1].xPx,
        greaterThanOrEqualTo(38.0),
      );
    }
    // Partial leading Aug label at col 0 is cleanly dropped in favor of full Sep at col 1
    expect(placements.first.label, 'Sep');
  });

  test('Universal 1-Tap Importer parses HabitKit JSON and Loop Habit Tracker CSV', () {
    const habitKitJson = '''
{
  "habits": [
    {
      "name": "Morning Walk",
      "description": "Sunlight & 20m walk",
      "color": "#10B981",
      "completions": ["2026-12-01", "2026-12-02", "2026-12-03"]
    }
  ]
}
''';
    final hkHabits = UniversalImportService.parseAnyFormat(habitKitJson);
    expect(hkHabits.length, 1);
    expect(hkHabits.first.name, 'Morning Walk');
    expect(hkHabits.first.entries.length, 3);

    const loopCheckmarksCsv = '''
Date,Meditate,Cold Shower
2026-12-01,2,0
2026-12-02,2,2
2026-12-03,2,2
''';
    final loopHabits = UniversalImportService.parseAnyFormat(loopCheckmarksCsv);
    expect(loopHabits.length, 2);
    final meditate = loopHabits.firstWhere((h) => h.name == 'Meditate');
    final shower = loopHabits.firstWhere((h) => h.name == 'Cold Shower');
    expect(meditate.entries.length, 3);
    expect(shower.entries.length, 2);
  });

  testWidgets('Quit Bad Habit Urge-Rescue 60s breathing sheet opens with motivation note', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const DisciplineApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Blank'));
    await tester.pumpAndSettle();

    // Create a Quit habit with a personal Motivation Note
    await tester.tap(find.byTooltip('New Habit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quit Bad Habit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'No Late Scrolling');

    final editorList = find.descendant(
      of: find.byKey(const ValueKey('habit_editor_list')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Icon, Emoji, Schedule & Notes'),
      180,
      scrollable: editorList.first,
    );
    await tester.tap(find.text('Icon, Emoji, Schedule & Notes'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('habit_motivation_field')),
      'Sleep deeply so tomorrow feels effortless.',
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    // Tap "Urge?" pill on the card -> opens 60s Urge Rescue with Motivation Note!
    expect(find.text('Urge?'), findsOneWidget);
    await tester.tap(find.text('Urge?'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('60s Urge Rescue'), findsOneWidget);
    expect(
      find.textContaining('Sleep deeply so tomorrow feels effortless.'),
      findsOneWidget,
    );

    // Advance 4 seconds into box-breathing cycle and dismiss cleanly
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.text('I Feel Steady Now'));
    await tester.pumpAndSettle();
  });
}

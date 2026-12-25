import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo/main.dart';
import 'package:todo/models/habit.dart';
import 'package:todo/services/notification_service.dart';

void main() {
  HabitEntry makeEntry(String habitId, DateTime day, double value) {
    final key = formatDateKey(day);
    return HabitEntry(
      id: '${habitId}_$key',
      habitId: habitId,
      date: key,
      value: value,
      updatedAt: day.toUtc(),
    );
  }

  group('Schedule-aware streak & consistency math', () {
    test('specificDays (Mon/Wed/Fri) does not break streak on rest days', () {
      // Thursday 2026-12-10
      final thu = DateTime(2026, 12, 10);
      final wed = DateTime(2026, 12, 9);
      final mon = DateTime(2026, 12, 7);
      final friPrev = DateTime(2026, 12, 4);

      final gym = Habit(
        id: 'gym',
        name: 'Gym',
        frequencyType: FrequencyType.specificDays,
        frequencyDays: const [1, 3, 5], // Mon, Wed, Fri
        createdAt: friPrev.toUtc(),
        updatedAt: thu.toUtc(),
        entries: {
          formatDateKey(friPrev): makeEntry('gym', friPrev, 1),
          formatDateKey(mon): makeEntry('gym', mon, 1),
          formatDateKey(wed): makeEntry('gym', wed, 1),
        },
      );

      // Thu is a rest day; Fri, Mon, Wed were all completed -> streak = 3!
      expect(gym.currentStreak(now: thu), 3);
      expect(gym.bestStreak(now: thu), 3);
      expect(gym.completionRate30d(now: thu), closeTo(100.0, 0.1));
      expect(gym.missedScheduledDays(now: thu), 0);
    });

    test('weekly goal (3x/week) preserves streak across qualifying weeks', () {
      // Wednesday 2026-12-09 (current week Mon Dec 7..Sun Dec 13)
      final wed = DateTime(2026, 12, 9);
      final mon = DateTime(2026, 12, 7);
      // Previous week: Mon Nov 30, Wed Dec 2, Fri Dec 4 (3/3 met!)
      final prev1 = DateTime(2026, 11, 30);
      final prev2 = DateTime(2026, 12, 2);
      final prev3 = DateTime(2026, 12, 4);

      final run = Habit(
        id: 'run',
        name: 'Run',
        frequencyType: FrequencyType.weekly,
        frequencyTarget: 3,
        createdAt: prev1.toUtc(),
        updatedAt: wed.toUtc(),
        entries: {
          formatDateKey(prev1): makeEntry('run', prev1, 1),
          formatDateKey(prev2): makeEntry('run', prev2, 1),
          formatDateKey(prev3): makeEntry('run', prev3, 1),
          formatDateKey(mon): makeEntry('run', mon, 1),
        },
      );

      // 1 in current week + 3 in previous qualifying week = 4
      expect(run.currentStreak(now: wed), 4);
      expect(run.bestStreak(now: wed), 4);
    });
  });

  group('Smart adaptive local notifications', () {
    final today = DateTime(2026, 12, 10);

    test('regular streak habit gets momentum notification copy', () {
      final entries = <String, HabitEntry>{};
      for (var i = 1; i <= 5; i++) {
        final d = today.subtract(Duration(days: i));
        entries[formatDateKey(d)] = makeEntry('h1', d, 1);
      }
      final habit = Habit(
        id: 'h1',
        name: 'Morning Run',
        createdAt: today.subtract(const Duration(days: 10)).toUtc(),
        updatedAt: today.toUtc(),
        entries: entries,
      );

      final copy = NotificationService.buildHabitNotificationCopy(
        habit,
        now: today,
      );
      expect(copy.tone, NotificationTone.momentum);
      expect(copy.title, contains('5d streak'));
      expect(copy.title, contains('Morning Run'));
    });

    test('neglected habit gets gentle zero-guilt rescue copy', () {
      final oldDay = today.subtract(const Duration(days: 4));
      final habit = Habit(
        id: 'h2',
        name: 'Read Daily',
        createdAt: today.subtract(const Duration(days: 10)).toUtc(),
        updatedAt: today.toUtc(),
        entries: {formatDateKey(oldDay): makeEntry('h2', oldDay, 1)},
      );

      final copy = NotificationService.buildHabitNotificationCopy(
        habit,
        now: today,
      );
      expect(copy.tone, NotificationTone.rescue);
      expect(copy.body, contains('Read Daily'));
      expect(copy.body, contains('3 days'));
    });

    test('partial numeric progress today gets finish-strong copy', () {
      final habit = Habit(
        id: 'h3',
        name: 'Hydrate',
        trackingType: TrackingType.count,
        targetValue: 8,
        unit: 'glasses',
        createdAt: today.subtract(const Duration(days: 3)).toUtc(),
        updatedAt: today.toUtc(),
        entries: {formatDateKey(today): makeEntry('h3', today, 5)},
      );

      final copy = NotificationService.buildHabitNotificationCopy(
        habit,
        now: today,
      );
      expect(copy.tone, NotificationTone.partial);
      expect(copy.body, contains('5 / 8 glasses'));
    });

    test('smart daily digest combines regular streak AND neglected habit', () {
      final streakEntries = <String, HabitEntry>{};
      for (var i = 1; i <= 4; i++) {
        final d = today.subtract(Duration(days: i));
        streakEntries[formatDateKey(d)] = makeEntry('reg', d, 1);
      }
      final regular = Habit(
        id: 'reg',
        name: 'Workout',
        createdAt: today.subtract(const Duration(days: 10)).toUtc(),
        updatedAt: today.toUtc(),
        entries: streakEntries,
      );
      final neglected = Habit(
        id: 'neg',
        name: 'Journal',
        createdAt: today.subtract(const Duration(days: 10)).toUtc(),
        updatedAt: today.toUtc(),
        entries: {
          formatDateKey(today.subtract(const Duration(days: 5))):
              makeEntry('neg', today.subtract(const Duration(days: 5)), 1),
        },
      );

      final digest = NotificationService.buildSmartDailyDigest(
        [regular, neglected],
        now: today,
      );
      expect(digest, isNotNull);
      expect(digest!.body, contains('Workout'));
      expect(digest.body, contains('Journal'));
    });

    test('smart daily digest returns null when all habits are already completed today', () {
      final done = Habit(
        id: 'd1',
        name: 'Stretch',
        createdAt: today.subtract(const Duration(days: 5)).toUtc(),
        updatedAt: today.toUtc(),
        entries: {formatDateKey(today): makeEntry('d1', today, 1)},
      );
      expect(
        NotificationService.buildSmartDailyDigest([done], now: today),
        isNull,
      );
    });

    test('computeUpcomingDates skips today if done and respects specificDays', () {
      // Thursday 2026-12-10 at 08:00
      final now = DateTime(2026, 12, 10, 8, 0);
      final mwfHabit = Habit(
        id: 'mwf',
        name: 'Strength',
        frequencyType: FrequencyType.specificDays,
        frequencyDays: const [1, 3, 5], // Mon, Wed, Fri
        reminderTime: '09:00',
        createdAt: now.subtract(const Duration(days: 5)).toUtc(),
        updatedAt: now.toUtc(),
      );

      final upcoming = NotificationService.computeUpcomingDates(
        mwfHabit,
        hour: 9,
        minute: 0,
        now: now,
        maxSlots: 3,
      );
      expect(upcoming.length, 3);
      // Should be Fri Dec 11, Mon Dec 14, Wed Dec 16
      expect(upcoming[0], DateTime(2026, 12, 11, 9, 0));
      expect(upcoming[1], DateTime(2026, 12, 14, 9, 0));
      expect(upcoming[2], DateTime(2026, 12, 16, 9, 0));

      // Daily habit already completed today -> skips today, starts tomorrow!
      final doneToday = Habit(
        id: 'daily_done',
        name: 'Water',
        reminderTime: '18:00',
        createdAt: now.subtract(const Duration(days: 2)).toUtc(),
        updatedAt: now.toUtc(),
        entries: {formatDateKey(now): makeEntry('daily_done', now, 1)},
      );
      final nextDates = NotificationService.computeUpcomingDates(
        doneToday,
        hour: 18,
        minute: 0,
        now: now,
        maxSlots: 2,
      );
      expect(nextDates.first, DateTime(2026, 12, 11, 18, 0));
    });
  });

  testWidgets(
    'Custom emoji habit, Pure OLED swatch & Smart Reminder preview',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const DisciplineApp());
      await tester.pumpAndSettle();

      // Complete 2-step zero-nag onboarding
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with 3 Habits'));
      await tester.pumpAndSettle();

      // Create a custom Emoji habit using expandable More Options
      await tester.tap(find.byTooltip('New Habit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Guitar Practice');
      final editorList = find.descendant(
        of: find.byKey(const ValueKey('habit_editor_list')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Icon, Emoji, Schedule & Notes'),
        200,
        scrollable: editorList.first,
      );
      await tester.tap(find.text('Icon, Emoji, Schedule & Notes'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Emojis'),
        220,
        scrollable: editorList.first,
      );
      await tester.tap(find.text('Emojis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('🎸'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      // Verify emoji habit is rendered on Dashboard
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('Guitar Practice'), findsOneWidget);
      expect(find.text('🎸'), findsOneWidget);

      // Settings -> Pure OLED swatch + Smart Daily Coach + Test Daily Reminder
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      final swatchList = find.descendant(
        of: find.byKey(const ValueKey('theme_preset_strip')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Pure OLED'),
        140,
        scrollable: swatchList,
      );
      await tester.ensureVisible(find.text('Pure OLED'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pure OLED'));
      await tester.pumpAndSettle();

      final settingsScroll = find.descendant(
        of: find.byKey(const ValueKey('settings_list')),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.text('Test Daily Reminder'),
        200,
        scrollable: settingsScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Smart Daily Coach'), findsOneWidget);
      await tester.tap(find.text('Test Daily Reminder'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Preview:'), findsOneWidget);
    },
  );

  testWidgets(
    'Local JSON Backup Import round-trip & Sunday-first Detail Monthly Calendar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const DisciplineApp());
      await tester.pumpAndSettle();

      // Start Blank in 2 taps
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start Blank'));
      await tester.pumpAndSettle();
      expect(find.text('Start your first grid'), findsOneWidget);

      // Go to Settings -> switch Week Starts On to Sunday -> Import a JSON Backup
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sunday'));
      await tester.pumpAndSettle();

      final settingsScroll2 = find.descendant(
        of: find.byKey(const ValueKey('settings_list')),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.text('Import Local Backup'),
        220,
        scrollable: settingsScroll2,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Import Local Backup'));
      await tester.pumpAndSettle();
      expect(find.text('Restore Local Backup'), findsOneWidget);

      const sampleBackup = '''
{
  "app": "To-Done",
  "version": 1,
  "habits": [
    {
      "id": "restored_h1",
      "name": "Cold Plunge",
      "description": "3 mins ice bath",
      "icon": "emoji:🧊",
      "color": "#38BDF8",
      "tracking_type": "boolean",
      "habit_mode": "build",
      "target_value": 1.0,
      "unit": "",
      "frequency_type": "daily",
      "frequency_target": 7,
      "frequency_days": [1,2,3,4,5,6,7],
      "category": "Health",
      "sort_order": 0,
      "is_archived": false,
      "created_at": "2026-12-01T08:00:00Z",
      "updated_at": "2026-12-10T08:00:00Z",
      "entries": []
    }
  ]
}
''';
      await tester.enterText(find.byType(TextField).last, sampleBackup);
      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();
      expect(find.text('Restored 1 habit from backup!'), findsOneWidget);

      // Switch back to Today tab -> Cold Plunge with 🧊 emoji is live!
      await tester.tap(find.byTooltip('Today'));
      await tester.pumpAndSettle();
      expect(find.text('Cold Plunge'), findsOneWidget);
      expect(find.text('🧊'), findsOneWidget);

      // Open Cold Plunge detail sheet and verify Monthly Calendar renders cleanly
      await tester.tap(find.text('Cold Plunge'));
      await tester.pumpAndSettle();
      expect(find.text('Contribution Grid'), findsOneWidget);
    },
  );
}

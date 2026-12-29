import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo/main.dart';
import 'package:todo/models/habit.dart';
import 'package:todo/widgets/to_done_wordmark.dart';

void main() {
  test('Habit streak and v2.0 quit-mode abstinence logic compute accurately', () {
    final today = dateOnly(DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    final twoDaysAgo = today.subtract(const Duration(days: 2));

    final buildHabit = Habit(
      id: 'b1',
      name: 'Read',
      trackingType: TrackingType.count,
      targetValue: 20,
      unit: 'pages',
      createdAt: twoDaysAgo.toUtc(),
      updatedAt: today.toUtc(),
      entries: {
        formatDateKey(twoDaysAgo): HabitEntry(
          id: 'e1',
          habitId: 'b1',
          date: formatDateKey(twoDaysAgo),
          value: 20,
          updatedAt: twoDaysAgo.toUtc(),
        ),
        formatDateKey(yesterday): HabitEntry(
          id: 'e2',
          habitId: 'b1',
          date: formatDateKey(yesterday),
          value: 25,
          updatedAt: yesterday.toUtc(),
        ),
        formatDateKey(today): HabitEntry(
          id: 'e3',
          habitId: 'b1',
          date: formatDateKey(today),
          value: 20,
          updatedAt: today.toUtc(),
        ),
      },
    );

    expect(buildHabit.currentStreak(now: today), 3);
    expect(buildHabit.bestStreak(now: today), 3);
    expect(buildHabit.totalCompletions(now: today), 3);

    final fourDaysAgo = today.subtract(const Duration(days: 4));
    final quitHabit = Habit(
      id: 'q1',
      name: 'No Soda',
      habitMode: HabitMode.quit,
      createdAt: fourDaysAgo.toUtc(),
      updatedAt: today.toUtc(),
      entries: {
        formatDateKey(twoDaysAgo): HabitEntry(
          id: 'qe1',
          habitId: 'q1',
          date: formatDateKey(twoDaysAgo),
          value: 1.0,
          entryKind: EntryKind.slip,
          updatedAt: twoDaysAgo.toUtc(),
        ),
      },
    );

    // Slip 2 days ago, clean yesterday (1d), unverified clean-so-far today (no premature completion!)
    expect(quitHabit.isSlippedOn(twoDaysAgo, now: today), isTrue);
    expect(quitHabit.isCompletedOn(today, now: today), isFalse);
    expect(quitHabit.currentStreak(now: today), 1);

    // Once user explicitly verifies today as a Clean Day, today completes and streak becomes 2
    final verifiedQuit = quitHabit.copyWith(
      entries: {
        ...quitHabit.entries,
        formatDateKey(today): HabitEntry(
          id: 'qe_today',
          habitId: 'q1',
          date: formatDateKey(today),
          value: 0.0,
          entryKind: EntryKind.progress,
          updatedAt: today.toUtc(),
        ),
      },
    );
    expect(verifiedQuit.isCompletedOn(today, now: today), isTrue);
    expect(verifiedQuit.currentStreak(now: today), 2);
  });

  testWidgets('DisciplineApp onboarding flows cleanly into dashboard & tabs', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const DisciplineApp());
    await tester.pumpAndSettle();

    // First-launch Welcome screen with transparent vector ToDoneWordmark
    expect(find.byType(ToDoneWordmark), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    // Starter habits picker (3 pre-selected) -> 2-step zero-nag onboarding!
    expect(find.text('Pick your first habits'), findsOneWidget);
    await tester.tap(find.text('Continue with 3 Habits'));
    await tester.pumpAndSettle();

    // Dashboard renders chosen habits immediately with Category Filter strip & Card Layout at top
    expect(find.text('Move Your Body'), findsOneWidget);
    expect(find.text('Today'), findsWidgets);
    expect(find.text('Fitness'), findsOneWidget);

    // Switch layouts right from the top of Today
    await tester.tap(find.byTooltip('Compact Bento'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Weekly Strip'));
    await tester.pumpAndSettle();

    // Navigate to Insights & Settings (single home for Theme & Week Start — no duplicate Card Layout)
    await tester.tap(find.byTooltip('Insights'));
    await tester.pumpAndSettle();
    expect(find.text('Combined Activity Grid'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('ATMOSPHERE & APPEARANCE'), findsOneWidget);
    expect(find.text('Card Layout'), findsNothing);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:habitarc/domain/habit_utils.dart';
import 'package:habitarc/domain/models/habit.dart';
import 'package:habitarc/domain/models/habit_log.dart';
import 'package:habitarc/domain/streak_engine/streak_engine.dart';

// Reference week — Oct 2026
// Mon=5, Tue=6, Wed=7, Thu=8, Fri=9
final mon = DateTime(2026, 10, 5);
final tue = DateTime(2026, 10, 6);
final wed = DateTime(2026, 10, 7);
final thu = DateTime(2026, 10, 8);
final fri = DateTime(2026, 10, 9);
final nextMon = DateTime(2026, 10, 12);

Habit dailyHabit({DateTime? createdAt}) => Habit(
      id: 'h1',
      name: 'Test',
      type: HabitType.yesNo,
      scheduleType: ScheduleType.daily,
      targetValue: 1.0,
      createdAt: createdAt ?? mon,
    );

// Mon, Wed, Fri
Habit mwfHabit({DateTime? createdAt}) => Habit(
      id: 'h2',
      name: 'Gym',
      type: HabitType.yesNo,
      scheduleType: ScheduleType.specificDays,
      scheduleDays: [1, 3, 5],
      targetValue: 1.0,
      createdAt: createdAt ?? mon,
    );

Habit countableHabit({double target = 20.0, DateTime? createdAt}) => Habit(
      id: 'h3',
      name: 'Read',
      type: HabitType.countable,
      scheduleType: ScheduleType.daily,
      targetValue: target,
      unit: 'pages',
      createdAt: createdAt ?? mon,
    );

Habit timedHabit({double target = 25.0, DateTime? createdAt}) => Habit(
      id: 'h4',
      name: 'Meditate',
      type: HabitType.timed,
      scheduleType: ScheduleType.daily,
      targetValue: target,
      unit: 'min',
      createdAt: createdAt ?? mon,
    );

Habit nPerWeekHabit({int n = 3, DateTime? createdAt}) => Habit(
      id: 'h5',
      name: 'Exercise',
      type: HabitType.yesNo,
      scheduleType: ScheduleType.nPerWeek,
      targetFrequency: n,
      targetValue: 1.0,
      createdAt: createdAt ?? DateTime(2026, 9, 28),
    );

Habit nPerMonthHabit({int n = 10, DateTime? createdAt}) => Habit(
      id: 'h6',
      name: 'Cook at home',
      type: HabitType.yesNo,
      scheduleType: ScheduleType.nPerMonth,
      targetFrequency: n,
      targetValue: 1.0,
      createdAt: createdAt ?? DateTime(2026, 10, 1),
    );

HabitLog doneLog(String habitId, String date, {double value = 1.0}) => HabitLog(
      id: '$habitId-$date',
      habitId: habitId,
      date: date,
      value: value,
      isCompleted: true,
      updatedAt: DateTime.now(),
    );

HabitLog missedLog(String habitId, String date, {double value = 0.0}) => HabitLog(
      id: '$habitId-$date',
      habitId: habitId,
      date: date,
      value: value,
      isCompleted: false,
      updatedAt: DateTime.now(),
    );

void main() {
  test('TEST-01: consecutive daily completions produce correct streak', () {
    final habit = dailyHabit(createdAt: mon);
    final logs = [
      doneLog('h1', '2026-10-05'),
      doneLog('h1', '2026-10-06'),
      doneLog('h1', '2026-10-07'),
    ];
    final result = StreakEngine.compute(habit, logs, wed);
    expect(result.currentStreak, 3);
    expect(result.longestStreak, 3);
  });

  test('TEST-02: missing a daily day breaks the streak', () {
    final habit = dailyHabit(createdAt: mon);
    final logs = [
      doneLog('h1', '2026-10-05'), // Mon
      // Tue missed
      doneLog('h1', '2026-10-07'), // Wed
    ];
    final result = StreakEngine.compute(habit, logs, wed);
    expect(result.currentStreak, 1);
    expect(result.longestStreak, 1);
  });

  test('TEST-03: today not logged yet does not break streak (grace period)', () {
    final habit = dailyHabit(createdAt: mon);
    final logs = [
      doneLog('h1', '2026-10-05'), // Mon
      doneLog('h1', '2026-10-06'), // Tue
      // Wed (today) not yet logged
    ];
    final result = StreakEngine.compute(habit, logs, wed);
    expect(result.currentStreak, 2);
  });

  test('TEST-04: brand new habit with no logs has zero streak', () {
    final habit = dailyHabit(createdAt: mon);
    final result = StreakEngine.compute(habit, [], mon);
    expect(result.currentStreak, 0);
    expect(result.longestStreak, 0);
    expect(result.completionRate, 0.0);
    expect(result.totalCompletions, 0);
  });

  test('TEST-05: unscheduled days do not penalize a specificDays streak', () {
    final habit = mwfHabit(createdAt: mon);
    final logs = [
      doneLog('h2', '2026-10-05'), // Mon
      // Tue — not scheduled
      doneLog('h2', '2026-10-07'), // Wed
    ];
    final result = StreakEngine.compute(habit, logs, wed);
    expect(result.currentStreak, 2);
  });

  test('TEST-06: missing a scheduled day breaks the streak', () {
    final habit = mwfHabit(createdAt: mon);
    final logs = [
      doneLog('h2', '2026-10-05'), // Mon
      // Wed missed (it IS scheduled)
      doneLog('h2', '2026-10-09'), // Fri
    ];
    final result = StreakEngine.compute(habit, logs, fri);
    expect(result.currentStreak, 1);
  });

  test('TEST-07: weekend gap after Fri does not break streak on next Mon', () {
    final habit = mwfHabit(createdAt: mon);
    final logs = [
      doneLog('h2', '2026-10-05'), // Mon
      doneLog('h2', '2026-10-07'), // Wed
      doneLog('h2', '2026-10-09'), // Fri
      // Sat, Sun — not scheduled, so no logs needed
    ];
    // On Monday morning before logging, streak should still be 3
    final result = StreakEngine.compute(habit, logs, nextMon);
    expect(result.currentStreak, 3);
  });

  test('TEST-08: partial progress below target is incomplete', () {
    final habit = countableHabit(target: 20.0, createdAt: mon);
    final logs = [
      missedLog('h3', '2026-10-05', value: 12.0),
    ];
    final result = StreakEngine.compute(habit, logs, mon);
    expect(result.currentStreak, 0);
    expect(result.totalCompletions, 0);
  });

  test('TEST-09: progress exceeding target counts as completed', () {
    final habit = countableHabit(target: 20.0, createdAt: mon);
    final logs = [
      doneLog('h3', '2026-10-05', value: 35.0),
    ];
    final result = StreakEngine.compute(habit, logs, mon);
    expect(result.currentStreak, 1);
  });

  test('TEST-10: timed habit at exact target counts as completed', () {
    final habit = timedHabit(target: 25.0, createdAt: mon);
    final logs = [
      doneLog('h4', '2026-10-05', value: 25.0),
    ];
    final result = StreakEngine.compute(habit, logs, mon);
    expect(result.currentStreak, 1);
  });

  test('TEST-11: correcting a past missed day reconnects the streak', () {
    final habit = countableHabit(target: 20.0, createdAt: mon);

    final logsBefore = [
      missedLog('h3', '2026-10-05', value: 12.0), // 12 < 20
      doneLog('h3', '2026-10-06', value: 20.0),
      doneLog('h3', '2026-10-07', value: 25.0),
    ];
    final before = StreakEngine.compute(habit, logsBefore, wed);
    expect(before.currentStreak, 2);

    final logsAfter = [
      doneLog('h3', '2026-10-05', value: 20.0), // corrected
      doneLog('h3', '2026-10-06', value: 20.0),
      doneLog('h3', '2026-10-07', value: 25.0),
    ];
    final after = StreakEngine.compute(habit, logsAfter, wed);
    expect(after.currentStreak, 3);
  });

  test('TEST-12: longest streak is preserved after current streak resets', () {
    final createdAt = DateTime(2026, 9, 28);
    final habit = dailyHabit(createdAt: createdAt);

    final logs = <HabitLog>[];
    DateTime d = createdAt;
    for (int i = 0; i < 10; i++) {
      final key =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      logs.add(doneLog('h1', key));
      d = d.add(const Duration(days: 1));
    }
    // Oct 8 missed, Oct 9 done
    logs.add(doneLog('h1', '2026-10-09'));

    final result = StreakEngine.compute(habit, logs, fri);
    expect(result.currentStreak, 1);
    expect(result.longestStreak, 10);
  });

  test('TEST-13: nPerWeek — completing 3 days gives streak of 3 (day-by-day)', () {
    final habit = nPerWeekHabit(n: 3, createdAt: mon);
    final logs = [
      doneLog('h5', '2026-10-05'), // Mon
      doneLog('h5', '2026-10-07'), // Wed
      doneLog('h5', '2026-10-09'), // Fri
    ];
    final result = StreakEngine.compute(habit, logs, fri);
    // Streak = 3 individual completed days.
    expect(result.currentStreak, 3);
    expect(result.completionRate, closeTo(3 / 5, 0.01)); // 3 done out of 5 days Mon–Fri
  });

  test('TEST-14: nPerWeek — week ends with fewer than N completions → streak resets', () {
    // Habit created Sep 28 (Sun of W39). Week W39 has 3 days: Sep 28, 29, 30.
    // Only 2 done → quota failed → current streak on Mon (new week) = 0.
    final createdAt = DateTime(2026, 9, 28);
    final habit = nPerWeekHabit(n: 3, createdAt: createdAt);
    final logs = [
      doneLog('h5', '2026-09-28'),
      doneLog('h5', '2026-09-29'),
      // only 2 that week, target 3
    ];
    final result = StreakEngine.compute(habit, logs, mon);
    // W39 failed (2 < 3 effective target). New week W41 has no completions.
    expect(result.currentStreak, 0);
  });

  test('TEST-15: nPerWeek — two full qualifying weeks produce correct running streak', () {
    // W39 (Sep 28 - Oct 4): 3 completions → quota met.
    // W40 (Oct 5 - Oct 11): 3 completions → quota met.
    // Streak on Fri Oct 9 = 3+3 = 6 individual days across both weeks.
    final createdAt = DateTime(2026, 9, 28);
    final habit = nPerWeekHabit(n: 3, createdAt: createdAt);
    final logs = [
      doneLog('h5', '2026-09-28'),
      doneLog('h5', '2026-09-30'),
      doneLog('h5', '2026-10-02'),
      doneLog('h5', '2026-10-05'),
      doneLog('h5', '2026-10-07'),
      doneLog('h5', '2026-10-09'),
    ];
    final result = StreakEngine.compute(habit, logs, fri);
    expect(result.currentStreak, 6); // 6 completed days in a row
    expect(result.longestStreak, greaterThanOrEqualTo(6));
  });

  test('TEST-16: nPerMonth — completing 5 days gives streak of 5', () {
    final habit = nPerMonthHabit(n: 5, createdAt: DateTime(2026, 10, 1));
    final logs = [
      doneLog('h6', '2026-10-01'),
      doneLog('h6', '2026-10-03'),
      doneLog('h6', '2026-10-05'),
      doneLog('h6', '2026-10-07'),
      doneLog('h6', '2026-10-09'),
    ];
    final result = StreakEngine.compute(habit, logs, fri);
    expect(result.currentStreak, 5);
  });

  test('TEST-17: logs at 23:59 and 00:01 go to different date keys', () {
    final habit = dailyHabit(createdAt: mon);
    final logs = [
      HabitLog(
        id: 'h1-2026-10-05',
        habitId: 'h1',
        date: '2026-10-05',
        value: 1.0,
        isCompleted: true,
        updatedAt: DateTime(2026, 10, 5, 23, 59),
      ),
      HabitLog(
        id: 'h1-2026-10-06',
        habitId: 'h1',
        date: '2026-10-06',
        value: 1.0,
        isCompleted: true,
        updatedAt: DateTime(2026, 10, 6, 0, 1),
      ),
    ];
    final result = StreakEngine.compute(habit, logs, tue);
    expect(result.currentStreak, 2);
    expect(logs[0].date, isNot(equals(logs[1].date)));
  });

  // ---- Real-device failure scenarios from testing2.md ----

  test('TEST-18: daily habit created after time slot — retroactive past logs still count', () {
    // Device observation: "Wake up at 8" created at 22:57 with 08:00 reminder.
    // effectiveStartDate = Oct 11 (tomorrow). But user logged Oct 1,3,4,9,10
    // retroactively from the calendar. Streak engine must honour those logs.
    final habit = Habit(
      id: 'h-wakeup',
      name: 'Wake up at 8',
      type: HabitType.yesNo,
      scheduleType: ScheduleType.daily,
      targetValue: 1.0,
      timePreference: TimePreference.fixed,
      reminderTime: '08:00',
      createdAt: DateTime(2026, 10, 10, 22, 57), // created at 22:57
    );
    final today = DateTime(2026, 10, 10);
    final logs = [
      doneLog('h-wakeup', '2026-10-01'),
      doneLog('h-wakeup', '2026-10-03'),
      doneLog('h-wakeup', '2026-10-04'),
      doneLog('h-wakeup', '2026-10-09'),
      doneLog('h-wakeup', '2026-10-10'),
    ];
    final result = StreakEngine.compute(habit, logs, today);
    // Oct 10 and Oct 9 are done; Oct 8 has no log → streak = 2.
    expect(result.currentStreak, 2);
    // All 5 logs recorded, total must be 5.
    expect(result.totalCompletions, 5);
    // Rate is not 0% — past logs drive the numerator.
    expect(result.completionRate, greaterThan(0.0));
  });

  test('TEST-19: nPerWeek Day-1 single completion gives streak of 1', () {
    // Device observation: "Ran" created 23:31 Oct 10, completed once.
    // Old engine returned 0. New engine must return 1.
    final habit = Habit(
      id: 'h-ran',
      name: 'Ran',
      type: HabitType.yesNo,
      scheduleType: ScheduleType.nPerWeek,
      targetFrequency: 3,
      targetValue: 1.0,
      createdAt: DateTime(2026, 10, 10, 23, 31),
    );
    final today = DateTime(2026, 10, 10);
    final logs = [doneLog('h-ran', '2026-10-10')];
    final result = StreakEngine.compute(habit, logs, today);
    expect(result.currentStreak, 1);
    expect(result.completionRate, 1.0); // 1/1 = 100%
  });

  test('TEST-20: nPerWeek — mid-week rest days do not break live streak', () {
    // Mon: done, Tue: rest, Wed: done, Thu: rest, Fri: done
    // Streak on Fri = 3 (only completed days counted individually).
    final habit = nPerWeekHabit(n: 3, createdAt: mon);
    final logs = [
      doneLog('h5', '2026-10-05'), // Mon
      // Tue rest
      doneLog('h5', '2026-10-07'), // Wed
      // Thu rest
      doneLog('h5', '2026-10-09'), // Fri
    ];
    final result = StreakEngine.compute(habit, logs, fri);
    expect(result.currentStreak, 3);
  });

  test('TEST-21: nPerWeek — prorated first week (Saturday creation)', () {
    // Created Saturday Oct 10 with 3×/week target.
    // Only Saturday and Sunday are available in this week (2 days).
    // Effective target for week W41 = min(3, 2) = 2.
    // User completes Saturday only → 1 < 2 → week fails → streak = 1 (today done).
    final habit = Habit(
      id: 'h-sat',
      name: 'Run',
      type: HabitType.yesNo,
      scheduleType: ScheduleType.nPerWeek,
      targetFrequency: 3,
      targetValue: 1.0,
      createdAt: DateTime(2026, 10, 10, 23, 31), // Saturday
    );
    final today = DateTime(2026, 10, 10);
    final logs = [doneLog('h-sat', '2026-10-10')];
    final result = StreakEngine.compute(habit, logs, today);
    // Still in the live period (week not over) — streak should be 1.
    expect(result.currentStreak, 1);
  });

  test('TEST-22: completing today gives 100% rate immediately (periodic)', () {
    // Periodic Day-1: 1 completion today → rate = 1/1 = 100%.
    final habit = nPerWeekHabit(n: 3, createdAt: mon);
    final logs = [doneLog('h5', '2026-10-05')];
    final result = StreakEngine.compute(habit, logs, mon);
    expect(result.completionRate, 1.0);
  });

  test('TEST-23: dailyCount multi-times per day — effectiveTarget calculation and completion', () {
    // Habit with dailyCount = 3 (e.g. 3 times per day)
    final habit = Habit(
      id: 'h-multi',
      name: 'Drink Water',
      type: HabitType.yesNo,
      scheduleType: ScheduleType.daily,
      targetValue: 1.0,
      dailyCount: 3,
      createdAt: mon,
    );
    expect(habit.effectiveTarget, 3.0);

    // Countable with dailyCount = 2, targetValue = 20 pages
    final bookHabit = Habit(
      id: 'h-book',
      name: 'Read Book',
      type: HabitType.countable,
      scheduleType: ScheduleType.daily,
      targetValue: 20.0,
      dailyCount: 2,
      createdAt: mon,
    );
    expect(bookHabit.effectiveTarget, 40.0);

    // Timed with dailyCount = 2, targetValue = 900 seconds (15 min)
    final timedHabit = Habit(
      id: 'h-timed',
      name: 'Meditate',
      type: HabitType.timed,
      scheduleType: ScheduleType.daily,
      targetValue: 900.0,
      dailyCount: 2,
      createdAt: mon,
    );
    expect(timedHabit.effectiveTarget, 1800.0);
  });

  test('TEST-24: formatDurationSeconds helper works correctly across units', () {
    expect(formatDurationSeconds(0), '0s');
    expect(formatDurationSeconds(45), '45s');
    expect(formatDurationSeconds(60), '1m');
    expect(formatDurationSeconds(90), '1m 30s');
    expect(formatDurationSeconds(3600), '1h');
    expect(formatDurationSeconds(3660), '1h 1m');
    expect(formatDurationSeconds(3665), '1h 1m 5s');
  });

  test('TEST-25: timed habit stored in seconds — 15m session (900s) completion', () {
    final habit = Habit(
      id: 'h-meditate',
      name: 'Meditate',
      type: HabitType.timed,
      scheduleType: ScheduleType.daily,
      targetValue: 900.0, // 15 minutes = 900 seconds
      dailyCount: 1,
      createdAt: mon,
    );
    expect(habit.effectiveTarget, 900.0);

    // Log with 900s
    final logs = [
      HabitLog(
        id: 'l1',
        habitId: 'h-meditate',
        date: '2026-10-05',
        value: 900.0,
        isCompleted: true,
        updatedAt: mon,
      ),
    ];
    final result = StreakEngine.compute(habit, logs, mon);
    expect(result.currentStreak, 1);
  });
}


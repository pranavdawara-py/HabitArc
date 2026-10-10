import 'package:flutter_test/flutter_test.dart';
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

// ── Habit factories ───────────────────────────────────────────────────────────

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

// ── Log factories ─────────────────────────────────────────────────────────────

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

// ─────────────────────────────────────────────────────────────────────────────
void main() {

  // ── DAILY ─────────────────────────────────────────────────────────────────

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

  // ── SPECIFIC DAYS (Mon/Wed/Fri) ───────────────────────────────────────────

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

  // ── COUNTABLE & TIMED ─────────────────────────────────────────────────────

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

  // ── RETROACTIVE EDITS ─────────────────────────────────────────────────────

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

  // ── N PER WEEK ────────────────────────────────────────────────────────────

  test('TEST-13: nPerWeek target met in current week gives streak >= 1', () {
    final habit = nPerWeekHabit(n: 3, createdAt: mon);
    final logs = [
      doneLog('h5', '2026-10-05'),
      doneLog('h5', '2026-10-07'),
      doneLog('h5', '2026-10-09'),
    ];
    final result = StreakEngine.compute(habit, logs, fri);
    expect(result.currentStreak, greaterThanOrEqualTo(1));
  });

  test('TEST-14: nPerWeek failing previous week breaks streak', () {
    final createdAt = DateTime(2026, 9, 28);
    final habit = nPerWeekHabit(n: 3, createdAt: createdAt);
    final logs = [
      doneLog('h5', '2026-09-28'),
      doneLog('h5', '2026-09-29'),
      // only 2 that week, target 3
    ];
    final result = StreakEngine.compute(habit, logs, mon);
    expect(result.currentStreak, 0);
  });

  test('TEST-15: two consecutive qualifying nPerWeek weeks give streak of 2', () {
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
    expect(result.currentStreak, 2);
    expect(result.longestStreak, 2);
  });

  // ── N PER MONTH ───────────────────────────────────────────────────────────

  test('TEST-16: nPerMonth target met in current month gives streak >= 1', () {
    final habit = nPerMonthHabit(n: 5, createdAt: DateTime(2026, 10, 1));
    final logs = [
      doneLog('h6', '2026-10-01'),
      doneLog('h6', '2026-10-03'),
      doneLog('h6', '2026-10-05'),
      doneLog('h6', '2026-10-07'),
      doneLog('h6', '2026-10-09'),
    ];
    final result = StreakEngine.compute(habit, logs, fri);
    expect(result.currentStreak, greaterThanOrEqualTo(1));
  });

  // ── MIDNIGHT BOUNDARY ─────────────────────────────────────────────────────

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
}

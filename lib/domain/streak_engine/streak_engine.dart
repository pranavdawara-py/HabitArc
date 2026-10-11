import '../habit_utils.dart';
import '../models/habit.dart';
import '../models/habit_log.dart';
import '../models/streak_result.dart';

// Pure Dart streak calculator — no Flutter or sqflite imports.
// Always call compute() fresh when logs change; results are never cached here.
class StreakEngine {
  static StreakResult compute(
    Habit habit,
    List<HabitLog> logs,
    DateTime today,
  ) {
    switch (habit.scheduleType) {
      case ScheduleType.nPerWeek:
        return _computePeriodic(habit, logs, today, _PeriodUnit.week);
      case ScheduleType.nPerMonth:
        return _computePeriodic(habit, logs, today, _PeriodUnit.month);
      case ScheduleType.nPerYear:
        return _computePeriodic(habit, logs, today, _PeriodUnit.year);
      case ScheduleType.daily:
      case ScheduleType.specificDays:
        return _computeDaily(habit, logs, today);
    }
  }

  static StreakResult _computeDaily(
    Habit habit,
    List<HabitLog> logs,
    DateTime today,
  ) {
    final todayKey = _dateKey(today);
    final Map<String, HabitLog> logMap = {
      for (final log in logs) log.date: log,
    };

    // Use effectiveStartDate as the planned start, but also honour any logs the
    // user explicitly recorded before that date (e.g. retroactive entries via
    // the calendar). This prevents effectiveStartDate from silently discarding
    // existing completed days when the habit was created after its time slot.
    final plannedStart = effectiveStartDate(habit);
    final firstLogDate = logs.isEmpty
        ? plannedStart
        : logs
            .map((l) => DateTime.parse('${l.date}T00:00:00'))
            .reduce((a, b) => a.isBefore(b) ? a : b);
    final startDate =
        plannedStart.isBefore(firstLogDate) ? plannedStart : firstLogDate;

    // Walk backward from today. Unscheduled days are skipped without penalty.
    // Today is treated with grace not logged yet doesn't break the streak.
    int current = 0;
    DateTime cursor = _dateOnly(today);

    while (!cursor.isBefore(startDate)) {
      final key = _dateKey(cursor);

      if (!_isScheduled(habit, cursor)) {
        cursor = cursor.subtract(const Duration(days: 1));
        continue;
      }

      final log = logMap[key];
      final completed = log != null && log.isCompleted;

      if (key == todayKey) {
        if (completed) current++;
        cursor = cursor.subtract(const Duration(days: 1));
        continue;
      }

      if (completed) {
        current++;
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        break; // missed a past scheduled day streak over
      }
    }

    // Walk forward from effective start to find the longest run ever.
    int longest = 0;
    int running = 0;
    cursor = startDate;
    final todayDate = _dateOnly(today);

    while (!cursor.isAfter(todayDate)) {
      final key = _dateKey(cursor);

      if (!_isScheduled(habit, cursor)) {
        cursor = cursor.add(const Duration(days: 1));
        continue;
      }

      final log = logMap[key];
      final completed = log != null && log.isCompleted;

      if (completed) {
        running++;
        if (running > longest) longest = running;
      } else if (key != todayKey) {
        running = 0; // today's incompletion doesn't reset the run
      }

      cursor = cursor.add(const Duration(days: 1));
    }

    if (current > longest) longest = current;

    // Completion rate: walk from startDate up to and including today.
    // Past scheduled days always count toward the denominator.
    // Today counts only if already completed (gives immediate 100% feedback
    // on day-1 habits; doesn't penalise an in-progress day).
    int scheduledTotal = 0;
    int scheduledCompleted = 0;
    cursor = startDate;

    while (!cursor.isAfter(todayDate)) {
      if (_isScheduled(habit, cursor)) {
        final key = _dateKey(cursor);
        final log = logMap[key];
        final done = log != null && log.isCompleted;
        final isToday = key == todayKey;

        if (!isToday) {
          scheduledTotal++;
          if (done) scheduledCompleted++;
        } else if (done) {
          scheduledTotal++;
          scheduledCompleted++;
        }
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    final rate =
        scheduledTotal == 0 ? 0.0 : scheduledCompleted / scheduledTotal;
    final total = logs.where((l) => l.isCompleted).length;

    return StreakResult(
      currentStreak: current,
      longestStreak: longest,
      completionRate: rate,
      totalCompletions: total,
    );
  }

  static StreakResult _computePeriodic(
    Habit habit,
    List<HabitLog> logs,
    DateTime today,
    _PeriodUnit unit,
  ) {
    final target = habit.targetFrequency ?? 1;
    final todayKey = _dateKey(today);
    final todayDate = _dateOnly(today);

    final Map<String, HabitLog> logMap = {
      for (final log in logs) log.date: log,
    };

    // Count completed logs per period (used for quota checks).
    final Map<String, int> countByPeriod = {};
    for (final log in logs) {
      if (!log.isCompleted) continue;
      final date = DateTime.parse('${log.date}T00:00:00');
      final key = _periodKey(date, unit);
      countByPeriod[key] = (countByPeriod[key] ?? 0) + 1;
    }

    final startDate = effectiveStartDate(habit);

    // Current streak: walk day-by-day backward from today.
    // Each completed day adds +1.
    // Rest days within the live period are fine — they don't break the streak.
    // When we cross into a past period, check if that period's quota was met.
    // If not → the streak ends at that period boundary.
    int current = 0;
    DateTime cursor = todayDate;
    final currentPeriodStart = _periodStart(today, unit);

    while (!cursor.isBefore(startDate)) {
      final key = _dateKey(cursor);
      final log = logMap[key];
      final done = log != null && log.isCompleted;

      if (done) {
        current++;
        cursor = cursor.subtract(const Duration(days: 1));
        continue;
      }

      // Not done on this day. If we're still in the current live period,
      // rest days are allowed — keep walking back.
      final cursorPeriodStart = _periodStart(cursor, unit);
      final isLivePeriod = !cursorPeriodStart.isBefore(currentPeriodStart);
      if (isLivePeriod) {
        cursor = cursor.subtract(const Duration(days: 1));
        continue;
      }

      // This is a rest day in a past period. The past period's quota must
      // have been met for the streak to survive crossing that boundary.
      final periodKey = _periodKey(cursor, unit);
      final periodCount = countByPeriod[periodKey] ?? 0;
      final effectiveTarget = _proRatedTarget(
        periodStart: cursorPeriodStart,
        unit: unit,
        startDate: startDate,
        target: target,
      );

      if (periodCount >= effectiveTarget) {
        // Quota was met for this period; skip this rest day and continue back.
        cursor = cursor.subtract(const Duration(days: 1));
        continue;
      }

      // Past period failed its quota — streak ends here.
      break;
    }

    // Longest streak: walk forward day-by-day, same logic.
    int longest = 0;
    int running = 0;
    cursor = startDate;
    DateTime? runningPeriodStart;

    while (!cursor.isAfter(todayDate)) {
      final key = _dateKey(cursor);
      final log = logMap[key];
      final done = log != null && log.isCompleted;

      if (done) {
        running++;
        if (running > longest) longest = running;
        cursor = cursor.add(const Duration(days: 1));
        continue;
      }

      // Not done. Check if crossing into a new period where old one failed.
      final cursorPeriodStart = _periodStart(cursor, unit);
      final isLivePeriod = !cursorPeriodStart.isBefore(currentPeriodStart);

      if (isLivePeriod || key == todayKey) {
        cursor = cursor.add(const Duration(days: 1));
        continue;
      }

      // Past period rest day — did the period pass?
      if (runningPeriodStart == null ||
          cursorPeriodStart != runningPeriodStart) {
        runningPeriodStart = cursorPeriodStart;
        final periodKey = _periodKey(cursor, unit);
        final periodCount = countByPeriod[periodKey] ?? 0;
        final effectiveTarget = _proRatedTarget(
          periodStart: cursorPeriodStart,
          unit: unit,
          startDate: startDate,
          target: target,
        );
        if (periodCount < effectiveTarget) {
          running = 0; // period failed, reset run
        }
      }

      cursor = cursor.add(const Duration(days: 1));
    }

    if (current > longest) longest = current;

    // Completion rate: completed days / scheduled active days.
    // Same day-by-day approach as _computeDaily.
    // Today counts only if already completed.
    int scheduledTotal = 0;
    int scheduledCompleted = 0;
    cursor = startDate;

    while (!cursor.isAfter(todayDate)) {
      final key = _dateKey(cursor);
      final log = logMap[key];
      final done = log != null && log.isCompleted;
      final isToday = key == todayKey;

      if (!isToday) {
        scheduledTotal++;
        if (done) scheduledCompleted++;
      } else if (done) {
        scheduledTotal++;
        scheduledCompleted++;
      }

      cursor = cursor.add(const Duration(days: 1));
    }

    final rate =
        scheduledTotal == 0 ? 0.0 : scheduledCompleted / scheduledTotal;
    final total = logs.where((l) => l.isCompleted).length;

    return StreakResult(
      currentStreak: current,
      longestStreak: longest,
      completionRate: rate,
      totalCompletions: total,
    );
  }

  // Prorates the target for a period where the habit was created mid-period.
  // e.g. created on a Saturday with target 3×/week → only 2 days available,
  // so effective target = min(3, 2) = 2.
  static int _proRatedTarget({
    required DateTime periodStart,
    required _PeriodUnit unit,
    required DateTime startDate,
    required int target,
  }) {
    final nextStart = _nextPeriodStart(periodStart, unit);
    final activeStart =
        startDate.isAfter(periodStart) ? startDate : periodStart;
    final daysAvailable = nextStart.difference(activeStart).inDays;
    return daysAvailable < target ? daysAvailable.clamp(1, target) : target;
  }

  static bool _isScheduled(Habit habit, DateTime day) {
    switch (habit.scheduleType) {
      case ScheduleType.daily:
        return true;
      case ScheduleType.specificDays:
        return habit.scheduleDays.contains(day.weekday);
      case ScheduleType.nPerWeek:
      case ScheduleType.nPerMonth:
      case ScheduleType.nPerYear:
        return true; // any day is a candidate; qualification is per-period
    }
  }

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static String _dateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _periodKey(DateTime dt, _PeriodUnit unit) {
    switch (unit) {
      case _PeriodUnit.week:
        // ISO week key: "2026-W41"
        final thursdayOfWeek = dt.subtract(Duration(days: dt.weekday - 4));
        final weekYear = thursdayOfWeek.year;
        final jan4 = DateTime(weekYear, 1, 4);
        final startOfWeek1 = jan4.subtract(Duration(days: jan4.weekday - 1));
        final weekNum = dt.difference(startOfWeek1).inDays ~/ 7 + 1;
        return '$weekYear-W${weekNum.toString().padLeft(2, '0')}';
      case _PeriodUnit.month:
        return '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      case _PeriodUnit.year:
        return '${dt.year}';
    }
  }

  static DateTime _periodStart(DateTime dt, _PeriodUnit unit) {
    switch (unit) {
      case _PeriodUnit.week:
        return _dateOnly(dt).subtract(Duration(days: dt.weekday - 1));
      case _PeriodUnit.month:
        return DateTime(dt.year, dt.month, 1);
      case _PeriodUnit.year:
        return DateTime(dt.year, 1, 1);
    }
  }

  static DateTime _nextPeriodStart(DateTime periodStart, _PeriodUnit unit) {
    switch (unit) {
      case _PeriodUnit.week:
        return periodStart.add(const Duration(days: 7));
      case _PeriodUnit.month:
        return DateTime(periodStart.year, periodStart.month + 1, 1);
      case _PeriodUnit.year:
        return DateTime(periodStart.year + 1, 1, 1);
    }
  }
}

enum _PeriodUnit { week, month, year }

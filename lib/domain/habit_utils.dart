import 'models/habit.dart';

/// Returns true when [habit] is scheduled to be performed on [date].
/// For periodic habits (nPerWeek / nPerMonth / nPerYear) the user may log
/// on any day, so this always returns true for them.
bool isScheduledOn(Habit habit, DateTime date) {
  switch (habit.scheduleType) {
    case ScheduleType.daily:
      return true;
    case ScheduleType.specificDays:
      return habit.scheduleDays.contains(date.weekday);
    case ScheduleType.nPerWeek:
    case ScheduleType.nPerMonth:
    case ScheduleType.nPerYear:
      return true;
  }
}

/// Returns true when [habit] should appear in the habit list for [date].
/// Combines an effectiveStartDate check (habit not yet "started") with the
/// per-day schedule check. Use this everywhere a screen decides whether to
/// show a habit on a given date.
bool isEligibleOn(Habit habit, DateTime date) {
  final dateOnly = DateTime(date.year, date.month, date.day);
  if (effectiveStartDate(habit).isAfter(dateOnly)) return false;
  return isScheduledOn(habit, date);
}

/// Returns the first calendar date on which this habit can be performed.
///
/// Rule:
/// - `flexible` (no scheduled time) → creation date itself is day 1.
/// - `fixed` → if the creation time is AFTER the scheduled time on creation
///   day, the habit "missed" its window for that day → day 1 is tomorrow.
/// - `range` → same logic but compared against the END of the window.
///
/// Example:
///   Created at 23:02, fixed time 06:00 → effective start = creation date + 1
///   Created at 05:00, fixed time 06:00 → effective start = creation date
///   Created at 23:50, fixed time 23:30 → effective start = creation date + 1
DateTime effectiveStartDate(Habit habit) {
  final created = habit.createdAt.toLocal();
  final createdDateOnly = DateTime(created.year, created.month, created.day);

  if (habit.timePreference == TimePreference.fixed &&
      habit.reminderTime != null) {
    final slot = _parseTimeOnDate(created, habit.reminderTime!);
    if (slot != null && created.isAfter(slot)) {
      return createdDateOnly.add(const Duration(days: 1));
    }
  }

  if (habit.timePreference == TimePreference.range &&
      habit.reminderTimeEnd != null) {
    final endSlot = _parseTimeOnDate(created, habit.reminderTimeEnd!);
    if (endSlot != null && created.isAfter(endSlot)) {
      return createdDateOnly.add(const Duration(days: 1));
    }
  }

  return createdDateOnly;
}

DateTime? _parseTimeOnDate(DateTime date, String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  return DateTime(date.year, date.month, date.day, hour, minute);
}

/// Formats a duration in seconds into a clean, human-readable string.
/// Examples: 45 -> "45s", 120 -> "2m", 150 -> "2m 30s", 3600 -> "1h", 3665 -> "1h 1m 5s"
String formatDurationSeconds(int totalSeconds) {
  if (totalSeconds <= 0) return '0s';
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  final s = totalSeconds % 60;

  if (h > 0) {
    if (m > 0 && s > 0) return '${h}h ${m}m ${s}s';
    if (m > 0) return '${h}h ${m}m';
    if (s > 0) return '${h}h ${s}s';
    return '${h}h';
  }
  if (m > 0) {
    if (s > 0) return '${m}m ${s}s';
    return '${m}m';
  }
  return '${s}s';
}


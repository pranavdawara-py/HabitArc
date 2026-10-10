// One row of progress for a habit on a specific day.
// The DB enforces a UNIQUE constraint on (habit_id, date) so there's only ever
// one log per habit per day — editing just updates the existing row.
class HabitLog {
  final String id;
  final String habitId;

  // Calendar date stored as "YYYY-MM-DD" — no time component so timezone
  // shifts don't accidentally move a log to the wrong day.
  final String date;

  // The actual progress logged:
  //   yesNo     → 1.0 = done, 0.0 = skipped/not done
  //   countable → the count, e.g. 12.0 pages
  //   timed     → minutes, e.g. 25.0
  final double value;

  // True when value >= the habit's targetValue at the time of logging.
  final bool isCompleted;

  // Optional note the user can attach, e.g. "ran outside instead of gym".
  final String? note;

  // Timestamp of the last edit — lets the streak engine know a past day was
  // retroactively corrected.
  final DateTime updatedAt;

  const HabitLog({
    required this.id,
    required this.habitId,
    required this.date,
    required this.value,
    required this.isCompleted,
    this.note,
    required this.updatedAt,
  });

  HabitLog copyWith({
    double? value,
    bool? isCompleted,
    String? note,
    DateTime? updatedAt,
  }) {
    return HabitLog(
      id: id,
      habitId: habitId,
      date: date,
      value: value ?? this.value,
      isCompleted: isCompleted ?? this.isCompleted,
      note: note ?? this.note,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'habit_id': habitId,
      'date': date,
      'value': value,
      'is_completed': isCompleted ? 1 : 0,
      'note': note,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory HabitLog.fromMap(Map<String, dynamic> m) {
    return HabitLog(
      id: m['id'] as String,
      habitId: m['habit_id'] as String,
      date: m['date'] as String,
      value: (m['value'] as num).toDouble(),
      isCompleted: (m['is_completed'] as int) == 1,
      note: m['note'] as String?,
      updatedAt: DateTime.parse(m['updated_at'] as String),
    );
  }
}

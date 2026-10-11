// What kind of progress the user logs for this habit.
enum HabitType {
  yesNo,      // Did it or didn't — no number needed
  countable,  // A count with a unit, e.g. 20 pages, 8 glasses of water
  timed,      // Duration in minutes, e.g. 30 min workout
}

// How the habit is scheduled — what counts as "completing the period".
enum ScheduleType {
  // Every single day without exception.
  daily,

  // A user-chosen list of days from all 7 (stored in scheduleDays).
  // Examples: Mon+Wed+Fri, weekends only, just every Tuesday.
  specificDays,

  // Just hit a count within a week — any days, user doesn't care which.
  // e.g. "work out 3 times this week"
  nPerWeek,

  // Hit a count within a calendar month — any days.
  // e.g. "read a book 10 times this month"
  nPerMonth,

  // Hit a count within a calendar year — any days.
  // e.g. "travel to a new city 4 times this year"
  nPerYear,
}

// Whether the reminder fires as a silent notification or a loud alarm.
// User chooses per habit — alarm is for things with a hard time like waking up,
// notification is for flexible reminders.
enum ReminderType {
  notification,
  alarm,
}

// Whether the habit has a fixed time, a flexible window, or no time at all.
enum TimePreference {
  // No specific time — user does it whenever.
  flexible,

  // A single target time, e.g. wake up at 6:00 AM.
  fixed,

  // A window the user wants to stay within, e.g. breakfast 7:00–9:00 AM.
  range,
}

class Habit {
  final String id;
  final String name;

  // Optional icon or emoji the user picks to identify the habit.
  final String? icon;

  final HabitType type;
  final ScheduleType scheduleType;

  // Used when scheduleType == specificDays.
  // ISO weekday numbers: 1=Mon, 2=Tue, ..., 7=Sun.
  // Empty for all other schedule types.
  final List<int> scheduleDays;

  // Used when scheduleType is nPerWeek / nPerMonth / nPerYear.
  // e.g. 3 means "3 times per week/month/year".
  final int? targetFrequency;

  // The numeric threshold to mark a day as completed:
  //   yesNo     → always 1.0
  //   countable → e.g. 20.0 (pages)
  //   timed     → e.g. 25.0 (minutes)
  final double targetValue;

  // Display unit for countable/timed habits, e.g. "pages", "min". Null for yes/no.
  final String? unit;

  // Whether and how the user wants to be reminded.
  final TimePreference timePreference;

  // "HH:mm" — the target time or start of the window. Null if timePreference == flexible.
  final String? reminderTime;

  // "HH:mm" — end of the time window. Only used when timePreference == range.
  final String? reminderTimeEnd;

  // Whether the reminder fires as a silent notification or a loud alarm.
  // User chooses per habit — alarm is for things with a hard time like waking up,
  // notification is for flexible reminders.
  final ReminderType? reminderType;

  final DateTime createdAt;
  final bool isArchived;

  // How many times per day this habit should be done.
  // For yesNo: tap the check N times to complete. For countable/timed: N sessions of targetValue each.
  final int dailyCount;

  // The threshold that marks the day as done: targetValue × dailyCount.
  double get effectiveTarget => targetValue * dailyCount;

  const Habit({
    required this.id,
    required this.name,
    this.icon,
    required this.type,
    required this.scheduleType,
    this.scheduleDays = const [],
    this.targetFrequency,
    required this.targetValue,
    this.unit,
    this.timePreference = TimePreference.flexible,
    this.reminderTime,
    this.reminderTimeEnd,
    this.reminderType,
    required this.createdAt,
    this.isArchived = false,
    this.dailyCount = 1,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'icon': icon,
      'type': type.name,
      'schedule_type': scheduleType.name,
      'schedule_days': scheduleDays.join(','),
      'target_frequency': targetFrequency,
      'target_value': targetValue,
      'unit': unit,
      'time_preference': timePreference.name,
      'reminder_time': reminderTime,
      'reminder_time_end': reminderTimeEnd,
      'reminder_type': reminderType?.name,
      'created_at': createdAt.toIso8601String(),
      'is_archived': isArchived ? 1 : 0,
      'daily_count': dailyCount,
    };
  }

  factory Habit.fromMap(Map<String, dynamic> m) {
    final rawDays = m['schedule_days'] as String? ?? '';
    final days = rawDays.isEmpty
        ? <int>[]
        : rawDays.split(',').map(int.parse).toList();

    return Habit(
      id: m['id'] as String,
      name: m['name'] as String,
      icon: m['icon'] as String?,
      type: HabitType.values.byName(m['type'] as String),
      scheduleType: ScheduleType.values.byName(m['schedule_type'] as String),
      scheduleDays: days,
      targetFrequency: m['target_frequency'] as int?,
      targetValue: (m['target_value'] as num).toDouble(),
      unit: m['unit'] as String?,
      timePreference: TimePreference.values.byName(
        m['time_preference'] as String? ?? 'flexible',
      ),
      reminderTime: m['reminder_time'] as String?,
      reminderTimeEnd: m['reminder_time_end'] as String?,
      reminderType: m['reminder_type'] != null
          ? ReminderType.values.byName(m['reminder_type'] as String)
          : null,
      createdAt: DateTime.parse(m['created_at'] as String),
      isArchived: (m['is_archived'] as int) == 1,
      dailyCount: (m['daily_count'] as int?) ?? 1,
    );
  }

  Habit copyWith({
    String? name,
    String? icon,
    HabitType? type,
    ScheduleType? scheduleType,
    List<int>? scheduleDays,
    int? targetFrequency,
    double? targetValue,
    String? unit,
    TimePreference? timePreference,
    String? reminderTime,
    String? reminderTimeEnd,
    ReminderType? reminderType,
    bool? isArchived,
    int? dailyCount,
  }) {
    return Habit(
      id: id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      type: type ?? this.type,
      scheduleType: scheduleType ?? this.scheduleType,
      scheduleDays: scheduleDays ?? this.scheduleDays,
      targetFrequency: targetFrequency ?? this.targetFrequency,
      targetValue: targetValue ?? this.targetValue,
      unit: unit ?? this.unit,
      timePreference: timePreference ?? this.timePreference,
      reminderTime: reminderTime ?? this.reminderTime,
      reminderTimeEnd: reminderTimeEnd ?? this.reminderTimeEnd,
      reminderType: reminderType ?? this.reminderType,
      createdAt: createdAt,
      isArchived: isArchived ?? this.isArchived,
      dailyCount: dailyCount ?? this.dailyCount,
    );
  }
}

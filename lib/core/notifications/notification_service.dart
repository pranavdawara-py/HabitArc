import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import '../../domain/habit_utils.dart';
import '../../domain/models/habit.dart';

// Handles scheduling, cancelling, and rescheduling all habit reminders.
// Call initialize() once at app startup before any other method.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    tz.initializeTimeZones();
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    } catch (_) {
      // Fallback for legacy aliases or unrecognized timezone names
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      } catch (_) {
        tz.setLocalLocation(tz.local);
      }
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      const InitializationSettings(android: androidInit),
    );

    // Request exact alarm permission on Android 12+
    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestExactAlarmsPermission();
    await androidPlugin?.requestNotificationsPermission();
  }

  // Schedules a daily repeating reminder for a habit at its reminder time.
  // Replaces any existing reminder for the same habit.
  Future<void> scheduleReminder(Habit habit) async {
    if (habit.reminderTime == null || habit.timePreference == TimePreference.flexible) {
      return;
    }

    await cancelReminder(habit.id);

    final parts = habit.reminderTime!.split(':');
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);
    final isAlarm = habit.reminderType == ReminderType.alarm;

    final notifId = _habitNotifId(habit.id);

    final androidDetails = AndroidNotificationDetails(
      isAlarm ? 'habitarc_alarms' : 'habitarc_reminders',
      isAlarm ? 'Habit Alarms' : 'Habit Reminders',
      channelDescription: isAlarm
          ? 'Loud alarms for time-critical habits'
          : 'Gentle reminders for flexible habits',
      importance: isAlarm ? Importance.max : Importance.high,
      priority: isAlarm ? Priority.max : Priority.high,
      fullScreenIntent: isAlarm,
      playSound: true,
    );

    await _plugin.zonedSchedule(
      notifId,
      habit.name,
      _buildBody(habit),
      _nextInstance(hour, minute),
      NotificationDetails(android: androidDetails),
      androidScheduleMode: isAlarm
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancelReminder(String habitId) async {
    await _plugin.cancel(_habitNotifId(habitId));
  }

  // Reschedules all habits — called after phone reboot.
  Future<void> rescheduleAll(List<Habit> habits) async {
    for (final habit in habits) {
      await scheduleReminder(habit);
    }
  }

  // Deterministic int ID from the habit UUID (notifications need int IDs).
  int _habitNotifId(String habitId) => habitId.hashCode.abs() % 100000;

  tz.TZDateTime _nextInstance(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
        tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  String _buildBody(Habit habit) {
    switch (habit.type) {
      case HabitType.yesNo:
        return 'Time to check off ${habit.name}!';
      case HabitType.countable:
        return 'Log your ${habit.unit ?? 'progress'} for ${habit.name}.';
      case HabitType.timed:
        return 'Start your ${formatDurationSeconds(habit.targetValue.toInt())} session for ${habit.name}.';
    }
  }
}

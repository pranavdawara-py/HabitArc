import 'package:flutter/material.dart';
import '../core/notifications/notification_service.dart';
import '../data/habit_repository.dart';
import '../domain/models/habit.dart';

// State for the HabitForm bottom sheet.
// Works in both create mode (habit == null) and edit mode (habit != null).
//
// All three TextEditingControllers live here so that:
// 1. They are created once and survive rebuilds caused by notifyListeners().
// 2. Their text stays stable when the user types — no cursor resets.
// 3. dispose() cleans them up reliably in one place.
class HabitFormLogic extends ChangeNotifier {
  HabitFormLogic({required HabitRepository repository}) : _repo = repository;

  final HabitRepository _repo;

  // True when editing an existing habit.
  Habit? _editingHabit;
  bool get isEditing => _editingHabit != null;

  bool isSaving = false;
  String? error;

  // All controllers live here — initialized once, never recreated inside build().
  final nameController = TextEditingController();
  final targetController = TextEditingController();
  final unitController = TextEditingController();

  // 3 separate controllers for timed habits: Hours, Minutes, Seconds.
  final timedHoursCtrl = TextEditingController();
  final timedMinsCtrl = TextEditingController();
  final timedSecsCtrl = TextEditingController();

  String icon = '✅';
  HabitType type = HabitType.yesNo;
  ScheduleType scheduleType = ScheduleType.daily;
  List<int> scheduleDays = [];
  int targetFrequency = 3;
  double targetValue = 1.0;
  String unit = '';
  int dailyCount = 1;
  TimePreference timePreference = TimePreference.flexible;
  String? reminderTime;       // "HH:mm"
  String? reminderTimeEnd;    // "HH:mm" — only for range
  ReminderType reminderType = ReminderType.notification;

  // Call this when opening the form in edit mode.
  void initFromHabit(Habit habit) {
    _editingHabit = habit;
    nameController.text = habit.name;
    icon = habit.icon ?? '✅';
    type = habit.type;
    scheduleType = habit.scheduleType;
    scheduleDays = List.from(habit.scheduleDays);
    targetFrequency = habit.targetFrequency ?? 3;
    targetValue = habit.targetValue;
    unit = habit.unit ?? '';
    dailyCount = habit.dailyCount;
    timePreference = habit.timePreference;
    reminderTime = habit.reminderTime;
    reminderTimeEnd = habit.reminderTimeEnd;
    reminderType = habit.reminderType ?? ReminderType.notification;

    // Sync controllers to new values.
    _syncControllers();
    notifyListeners();
  }

  // Sync controller text to match current logic state.
  // Called after initFromHabit and after setType (which may reset targetValue).
  void _syncControllers() {
    if (type == HabitType.timed) {
      final totalSec = targetValue.toInt();
      final h = totalSec ~/ 3600;
      final m = (totalSec % 3600) ~/ 60;
      final s = totalSec % 60;
      timedHoursCtrl.text = h > 0 ? '$h' : '';
      timedMinsCtrl.text = m > 0 ? '$m' : '';
      timedSecsCtrl.text = s > 0 ? '$s' : '';
    } else {
      targetController.text = targetValue > 0 && type != HabitType.yesNo
          ? '${targetValue.toInt()}'
          : '';
      unitController.text = unit;
    }
  }

  void setIcon(String v) { icon = v; notifyListeners(); }

  void setType(HabitType v) {
    type = v;
    // Reset target when switching to yesNo; set reasonable defaults for others.
    if (v == HabitType.yesNo) {
      targetValue = 1.0;
      targetController.clear();
      timedHoursCtrl.clear();
      timedMinsCtrl.clear();
      timedSecsCtrl.clear();
    } else if (v == HabitType.timed) {
      if (targetValue <= 1.0) {
        // Default timed target: 15 minutes (900 seconds)
        targetValue = 900.0;
        timedHoursCtrl.text = '';
        timedMinsCtrl.text = '15';
        timedSecsCtrl.text = '';
      } else {
        _syncControllers();
      }
    } else if (v == HabitType.countable) {
      if (targetValue > 1000) targetValue = 10.0;
      targetController.text = targetValue > 0 ? '${targetValue.toInt()}' : '';
    }
    notifyListeners();
  }

  void setScheduleType(ScheduleType v) { scheduleType = v; notifyListeners(); }

  void toggleDay(int weekday) {
    if (scheduleDays.contains(weekday)) {
      scheduleDays = scheduleDays.where((d) => d != weekday).toList();
    } else {
      scheduleDays = [...scheduleDays, weekday]..sort();
    }
    notifyListeners();
  }

  void setTargetFrequency(int v) { targetFrequency = v; notifyListeners(); }

  void setDailyCount(int v) {
    dailyCount = v.clamp(1, 99);
    notifyListeners();
  }

  // Updates targetValue from the 3 timed controllers (Hours, Minutes, Seconds).
  void updateTimedTarget() {
    final h = int.tryParse(timedHoursCtrl.text.trim()) ?? 0;
    final m = int.tryParse(timedMinsCtrl.text.trim()) ?? 0;
    final s = int.tryParse(timedSecsCtrl.text.trim()) ?? 0;
    targetValue = (h * 3600 + m * 60 + s).toDouble();
    notifyListeners();
  }

  // Called by TextField.onChanged — updates logic value without touching the
  // controller (the user is typing; the controller already has the right text).
  void setTargetValue(double v) { targetValue = v; notifyListeners(); }

  // Called by TextField.onChanged for the unit field.
  void setUnit(String v) { unit = v; notifyListeners(); }

  void setTimePreference(TimePreference v) {
    timePreference = v;
    if (v == TimePreference.flexible) {
      reminderTime = null;
      reminderTimeEnd = null;
    }
    notifyListeners();
  }

  void setReminderTime(String? v) { reminderTime = v; notifyListeners(); }
  void setReminderTimeEnd(String? v) { reminderTimeEnd = v; notifyListeners(); }
  void setReminderType(ReminderType v) { reminderType = v; notifyListeners(); }

  String? validate() {
    if (nameController.text.trim().isEmpty) return 'Name is required.';
    if (scheduleType == ScheduleType.specificDays && scheduleDays.isEmpty) {
      return 'Pick at least one day.';
    }
    if (type == HabitType.timed && targetValue <= 0) {
      return 'Target time must be at least 1 second.';
    }
    if (type == HabitType.countable && targetValue <= 0) {
      return 'Target must be greater than 0.';
    }
    if (dailyCount < 1) {
      return 'Daily frequency must be at least 1.';
    }
    return null;
  }

  Future<bool> save() async {
    final validationError = validate();
    if (validationError != null) {
      error = validationError;
      notifyListeners();
      return false;
    }

    isSaving = true;
    error = null;
    notifyListeners();

    try {
      final habit = Habit(
        id: _editingHabit?.id ?? _repo.generateId(),
        name: nameController.text.trim(),
        icon: icon.isEmpty ? null : icon,
        type: type,
        scheduleType: scheduleType,
        scheduleDays: scheduleDays,
        targetFrequency: (scheduleType == ScheduleType.nPerWeek ||
                scheduleType == ScheduleType.nPerMonth ||
                scheduleType == ScheduleType.nPerYear)
            ? targetFrequency
            : null,
        targetValue: type == HabitType.yesNo ? 1.0 : targetValue,
        unit: type == HabitType.countable ? unit : null,
        timePreference: timePreference,
        reminderTime: timePreference != TimePreference.flexible
            ? reminderTime
            : null,
        reminderTimeEnd: timePreference == TimePreference.range
            ? reminderTimeEnd
            : null,
        reminderType: timePreference != TimePreference.flexible
            ? reminderType
            : null,
        createdAt: _editingHabit?.createdAt ?? DateTime.now(),
        dailyCount: dailyCount,
      );

      if (isEditing) {
        await _repo.updateHabit(habit);
      } else {
        await _repo.addHabit(habit);
      }
      // Schedule or cancel the reminder based on the saved habit.
      await NotificationService.instance.scheduleReminder(habit);
      return true;
    } catch (e) {
      error = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> archive() async {
    if (_editingHabit == null) return;
    await _repo.archiveHabit(_editingHabit!.id);
  }

  Future<void> delete() async {
    if (_editingHabit == null) return;
    await _repo.deleteHabit(_editingHabit!.id);
  }

  @override
  void dispose() {
    nameController.dispose();
    targetController.dispose();
    unitController.dispose();
    timedHoursCtrl.dispose();
    timedMinsCtrl.dispose();
    timedSecsCtrl.dispose();
    super.dispose();
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import '../core/utils/date_utils.dart';
import '../data/habit_repository.dart';
import '../domain/habit_utils.dart';
import '../domain/models/habit.dart';
import '../domain/models/habit_log.dart';

enum DayStatus {
  green, // All scheduled daily/specificDays habits completed
  red, // At least one scheduled habit has no log
  none, // Rest day, partial, future, or periodic habits
}

class HabitWithLog {
  const HabitWithLog({required this.habit, this.log});
  final Habit habit;
  final HabitLog? log;
}

// State controller for the Calendar tab.
class CalendarLogic extends ChangeNotifier {
  CalendarLogic({required HabitRepository repository}) : _repo = repository {
    _mutationSub = _repo.mutations.listen(_onMutation);
  }

  final HabitRepository _repo;
  late final StreamSubscription<HabitMutationEvent> _mutationSub;
  bool _disposed = false;

  bool isLoading = true;
  String? error;

  DateTime selectedMonth = DateTime.now();
  DateTime? selectedDate;

  List<Habit> _habits = [];
  Map<String, List<HabitLog>> _allLogs = {};

  DayStatus statusForDate(DateTime date) {
    final today = _today;
    if (date.isAfter(today)) return DayStatus.none;

    final fixed = _habits.where((h) =>
        (h.scheduleType == ScheduleType.daily ||
            h.scheduleType == ScheduleType.specificDays) &&
        isEligibleOn(h, date)).toList();

    if (fixed.isEmpty) return DayStatus.none;

    final dk = dateKey(date);
    bool allDone = true;
    bool anyMissed = false;

    for (final habit in fixed) {
      final log = _logForHabitOnDate(habit.id, dk);
      if (log == null) {
        anyMissed = true;
        allDone = false;
      } else if (!log.isCompleted) {
        allDone = false;
      }
    }

    if (allDone) return DayStatus.green;
    if (anyMissed) return DayStatus.red;
    return DayStatus.none;
  }

  List<HabitWithLog> habitsForDate(DateTime date) {
    final dk = dateKey(date);
    return _habits
        .where((h) => isEligibleOn(h, date))
        .map((h) => HabitWithLog(habit: h, log: _logForHabitOnDate(h.id, dk)))
        .toList();
  }

  bool get isCurrentMonthSelected {
    final now = DateTime.now();
    return selectedMonth.year == now.year && selectedMonth.month == now.month;
  }

  void goToPreviousMonth() {
    selectedMonth = DateTime(selectedMonth.year, selectedMonth.month - 1);
    selectedDate = null;
    _notify();
  }

  void goToNextMonth() {
    selectedMonth = DateTime(selectedMonth.year, selectedMonth.month + 1);
    selectedDate = null;
    _notify();
  }

  void jumpToToday() {
    final now = DateTime.now();
    selectedMonth = DateTime(now.year, now.month);
    selectedDate = _today;
    _notify();
  }

  void selectDate(DateTime date) {
    selectedDate = date == selectedDate ? null : date;
    _notify();
  }

  Future<void> logForDate(Habit habit, DateTime date, double value) async {
    await _repo.logProgress(habit: habit, date: date, value: value);
  }

  Future<void> load() async {
    isLoading = true;
    error = null;
    _notify();
    try {
      await _fetchAll();
    } catch (e) {
      error = e.toString();
    } finally {
      isLoading = false;
      _notify();
    }
  }

  Future<void> silentRefresh() async {
    try {
      await _fetchAll();
    } catch (e) {
      error = e.toString();
    }
    _notify();
  }

  Future<void> _fetchAll() async {
    _habits = await _repo.getActiveHabits();
    _allLogs = await _repo.getAllLogsGrouped();
  }

  void _onMutation(HabitMutationEvent event) {
    if (_disposed) return;

    if (event.streak == null) {
      silentRefresh();
      return;
    }

    if (event.log != null) {
      final log = event.log!;
      final logs = _allLogs[log.habitId] ?? [];
      final idx = logs.indexWhere((l) => l.date == log.date);
      if (idx >= 0) {
        logs[idx] = log;
      } else {
        logs.add(log);
      }
      _allLogs[log.habitId] = logs;
      _notify();
    }
  }

  HabitLog? _logForHabitOnDate(String habitId, String dk) {
    final logs = _allLogs[habitId];
    if (logs == null) return null;
    try {
      return logs.firstWhere((l) => l.date == dk);
    } catch (_) {
      return null;
    }
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _mutationSub.cancel();
    super.dispose();
  }
}

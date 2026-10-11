import 'package:flutter/material.dart';
import '../data/habit_repository.dart';
import '../domain/models/habit.dart';
import '../domain/models/habit_log.dart';
import '../domain/models/streak_result.dart';
import '../domain/streak_engine/streak_engine.dart';

// State for the HabitDetail screen.
class HabitDetailLogic extends ChangeNotifier {
  HabitDetailLogic({required HabitRepository repository, required String habitId})
      : _repo = repository,
        _habitId = habitId;

  final HabitRepository _repo;
  final String _habitId;

  bool isLoading = true;
  String? error;

  Habit? habit;

  // Raw list preserved so StreakEngine can consume it directly.
  List<HabitLog> logs = [];

  // Map of date string to log for calendar heatmap lookup.
  Map<String, HabitLog> _logMap = {};

  StreakResult streak = const StreakResult.empty();

  // Which month the calendar is showing (starts at current month).
  DateTime calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      habit = await _repo.getHabitById(_habitId);
      if (habit == null) {
        error = 'Habit not found.';
        return;
      }
      logs = await _repo.getLogsForHabit(_habitId);
      _indexLogs();
      streak = StreakEngine.compute(habit!, logs, DateTime.now());
    } catch (e) {
      error = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void goToPreviousMonth() {
    calendarMonth =
        DateTime(calendarMonth.year, calendarMonth.month - 1);
    notifyListeners();
  }

  void goToNextMonth() {
    final now = DateTime.now();
    final next = DateTime(calendarMonth.year, calendarMonth.month + 1);
    if (!next.isAfter(DateTime(now.year, now.month))) {
      calendarMonth = next;
      notifyListeners();
    }
  }

  bool get canGoForward {
    final now = DateTime.now();
    return calendarMonth.year < now.year ||
        (calendarMonth.year == now.year &&
            calendarMonth.month < now.month);
  }

  // O(1) lookup used by CalendarHeatmap — replaces the old firstWhere linear scan.
  HabitLog? logForDate(String dateKey) => _logMap[dateKey];

  Future<void> updatePastLog(DateTime date, double value) async {
    if (habit == null) return;
    await _repo.logProgress(habit: habit!, date: date, value: value);
    logs = await _repo.getLogsForHabit(_habitId);
    _indexLogs();
    streak = StreakEngine.compute(habit!, logs, DateTime.now());
    notifyListeners();
  }

  // Rebuilds the O(1) date-key → log index from the raw list.
  // Called after every load() and updatePastLog() that mutates [logs].
  void _indexLogs() {
    _logMap = {for (final log in logs) log.date: log};
  }
}

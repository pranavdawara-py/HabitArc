import 'dart:async';
import 'package:flutter/material.dart';
import '../core/utils/date_utils.dart';
import '../data/habit_repository.dart';
import '../domain/models/habit.dart';
import '../domain/models/habit_log.dart';
import '../domain/models/streak_result.dart';

// State for the Habits tab — all active habits with streaks and weekly logs.
class HabitsLogic extends ChangeNotifier {
  HabitsLogic({required HabitRepository repository}) : _repo = repository {
    _mutationSub = _repo.mutations.listen(_onMutation);
  }

  final HabitRepository _repo;
  late final StreamSubscription<HabitMutationEvent> _mutationSub;
  bool _disposed = false;

  bool isLoading = true;
  String? error;

  List<Habit> habits = [];
  final Map<String, StreakResult> _streaks = {};
  // habitId -> list of all logs (all time).  Used for weekly dots.
  Map<String, List<HabitLog>> _allLogs = {};

  StreakResult streakFor(String habitId) =>
      _streaks[habitId] ?? const StreakResult.empty();

  // Returns the log for [habitId] on [date], or null.
  HabitLog? logFor(String habitId, DateTime date) {
    final dk = dateKey(date);
    final logs = _allLogs[habitId];
    if (logs == null) return null;
    try {
      return logs.firstWhere((l) => l.date == dk);
    } catch (_) {
      return null;
    }
  }

  // The current ISO week: Monday through today (max 7 days).
  List<DateTime> get currentWeek {
    final today = DateTime.now();
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return List.generate(
      today.weekday,
      (i) => DateTime(monday.year, monday.month, monday.day + i),
    );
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
    habits = await _repo.getActiveHabits();
    final allStreaks = await _repo.getAllStreaks();
    _streaks
      ..clear()
      ..addAll(allStreaks);
    _allLogs = await _repo.getAllLogsGrouped();
  }

  void _onMutation(HabitMutationEvent event) {
    if (_disposed) return;

    if (event.streak != null && _streaks.containsKey(event.habitId)) {
      _streaks[event.habitId] = event.streak!;
      // Also update the in-memory log list.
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
      }
      _notify();
    } else if (event.streak == null) {
      silentRefresh();
    }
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

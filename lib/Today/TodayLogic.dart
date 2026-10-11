import 'dart:async';
import 'package:flutter/material.dart';
import '../core/utils/date_utils.dart';
import '../data/habit_repository.dart';
import '../domain/habit_utils.dart';
import '../domain/models/habit.dart';
import '../domain/models/habit_log.dart';
import '../domain/models/streak_result.dart';

// UI model snapshot consumed by HabitCard.
class HabitCardState {
  const HabitCardState({
    required this.habit,
    required this.log,
    required this.streak,
    required this.isInteractionDisabled,
  });

  final Habit habit;
  final HabitLog? log;
  final StreakResult streak;
  final bool isInteractionDisabled;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HabitCardState &&
          other.habit == habit &&
          other.log == log &&
          other.streak == streak &&
          other.isInteractionDisabled == isInteractionDisabled;

  @override
  int get hashCode => Object.hash(habit, log, streak, isInteractionDisabled);
}

// State controller for the Daily tab.
class TodayLogic extends ChangeNotifier {
  TodayLogic({required HabitRepository repository}) : _repo = repository {
    _mutationSub = _repo.mutations.listen(_onMutation);
  }

  final HabitRepository _repo;
  late final StreamSubscription<HabitMutationEvent> _mutationSub;
  bool _disposed = false;

  bool isLoading = true;
  String? error;

  DateTime selectedDate = DateTime.now();

  List<Habit> _habits = [];
  final Map<String, HabitLog?> _logs = {};
  final Map<String, StreakResult> _streaks = {};

  bool get isViewingFuture {
    final today = _todayOnly;
    final sel = _dateOnly(selectedDate);
    return sel.isAfter(today);
  }

  bool get isViewingToday => _dateOnly(selectedDate) == _todayOnly;

  List<Habit> get pendingHabits =>
      _habits.where((h) => !(_logs[h.id]?.isCompleted ?? false)).toList();

  List<Habit> get completedHabits =>
      _habits.where((h) => _logs[h.id]?.isCompleted ?? false).toList();

  HabitLog? logFor(String habitId) => _logs[habitId];
  StreakResult streakFor(String habitId) =>
      _streaks[habitId] ?? const StreakResult.empty();

  HabitCardState cardStateFor(Habit habit) => HabitCardState(
        habit: habit,
        log: _logs[habit.id],
        streak: _streaks[habit.id] ?? const StreakResult.empty(),
        isInteractionDisabled: isViewingFuture,
      );

  String get dateLabel {
    final today = _todayOnly;
    final sel = _dateOnly(selectedDate);
    if (sel == today) return 'Today';
    if (sel == today.subtract(const Duration(days: 1))) return 'Yesterday';
    if (sel == today.add(const Duration(days: 1))) return 'Tomorrow';
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final base = '${days[sel.weekday - 1]}, ${months[sel.month - 1]} ${sel.day}';
    // Include year for dates outside the current year.
    return sel.year != today.year ? '$base, ${sel.year}' : base;
  }

  int get totalToday => _habits.length;
  int get doneToday => completedHabits.length;

  void goToPreviousDay() {
    selectedDate = selectedDate.subtract(const Duration(days: 1));
    silentRefresh();
  }

  void goToNextDay() {
    selectedDate = _dateOnly(selectedDate).add(const Duration(days: 1));
    silentRefresh();
  }

  void goToToday() {
    selectedDate = DateTime.now();
    silentRefresh();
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

  // Reloads data without triggering full loading indicators.
  Future<void> silentRefresh() async {
    try {
      await _fetchAll();
    } catch (e) {
      error = e.toString();
    }
    _notify();
  }

  Future<void> _fetchAll() async {
    final allHabits = await _repo.getActiveHabits();
    _habits = allHabits.where((h) => isEligibleOn(h, selectedDate)).toList();

    _logs.clear();
    _streaks.clear();

    if (_habits.isEmpty) return;

    final dateLogs = await _repo.getLogsForDate(selectedDate);
    final logByHabitId = {for (final l in dateLogs) l.habitId: l};
    final streakMap = await _repo.getAllStreaks();

    for (final habit in _habits) {
      _logs[habit.id] = logByHabitId[habit.id];
      _streaks[habit.id] = streakMap[habit.id] ?? const StreakResult.empty();
    }
  }

  void _onMutation(HabitMutationEvent event) {
    if (_disposed) return;

    if (event.streak == null) {
      silentRefresh();
      return;
    }

    bool changed = false;

    if (event.log != null) {
      final log = event.log!;
      final selectedKey = dateKey(selectedDate);
      if (log.date == selectedKey && _logs.containsKey(log.habitId)) {
        _logs[log.habitId] = log;
        changed = true;
      }
    }

    if (_streaks.containsKey(event.habitId)) {
      _streaks[event.habitId] = event.streak!;
      changed = true;
    }

    if (changed) _notify();
  }

  Future<void> toggleYesNo(Habit habit) async {
    if (isViewingFuture) return;
    final current = _logs[habit.id];
    final currentVal = current?.value ?? 0.0;
    final bool newCompleted;
    final double newValue;

    if (habit.dailyCount > 1) {
      if (current?.isCompleted ?? false) {
        newValue = 0.0;
        newCompleted = false;
      } else {
        newValue = (currentVal + 1.0).clamp(0.0, habit.dailyCount.toDouble());
        newCompleted = newValue >= habit.effectiveTarget;
      }
    } else {
      newCompleted = !(current?.isCompleted ?? false);
      newValue = newCompleted ? 1.0 : 0.0;
    }

    _logs[habit.id] = _optimisticLog(habit, current, newValue, newCompleted);
    _notify();

    try {
      await _repo.logProgress(
        habit: habit,
        date: selectedDate,
        value: newValue,
      );
    } catch (e) {
      _logs[habit.id] = current;
      error = e.toString();
      _notify();
    }
  }

  Future<void> stepValue(Habit habit, double delta) async {
    if (isViewingFuture) return;
    final current = _logs[habit.id];
    final oldValue = current?.value ?? 0.0;
    final newValue = (oldValue + delta).clamp(0.0, double.infinity);
    final newCompleted = newValue >= habit.effectiveTarget;

    _logs[habit.id] = _optimisticLog(habit, current, newValue, newCompleted);
    _notify();

    try {
      await _repo.logProgress(
        habit: habit,
        date: selectedDate,
        value: newValue,
      );
    } catch (e) {
      _logs[habit.id] = current;
      error = e.toString();
      _notify();
    }
  }

  Future<void> setExactValue(Habit habit, double value) async {
    if (isViewingFuture) return;
    final current = _logs[habit.id];
    final newCompleted = value >= habit.effectiveTarget;

    _logs[habit.id] = _optimisticLog(habit, current, value, newCompleted);
    _notify();

    try {
      await _repo.logProgress(
        habit: habit,
        date: selectedDate,
        value: value,
      );
    } catch (e) {
      _logs[habit.id] = current;
      error = e.toString();
      _notify();
    }
  }

  HabitLog _optimisticLog(
    Habit habit,
    HabitLog? existing,
    double value,
    bool isCompleted,
  ) {
    return HabitLog(
      id: existing?.id ?? '',
      habitId: habit.id,
      date: dateKey(selectedDate),
      value: value,
      isCompleted: isCompleted,
      note: existing?.note,
      updatedAt: DateTime.now(),
    );
  }

  DateTime get _todayOnly {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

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

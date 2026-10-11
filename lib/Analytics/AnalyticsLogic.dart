import 'dart:async';
import 'package:flutter/material.dart';
import '../data/habit_repository.dart';
import '../domain/models/habit.dart';
import '../domain/models/streak_result.dart';

// State for the Analytics tab.
// Loads all active habits and their streaks, sorts by current streak.
class AnalyticsLogic extends ChangeNotifier {
  AnalyticsLogic({required HabitRepository repository}) : _repo = repository {
    _mutationSub = _repo.mutations.listen(_onMutation);
  }

  bool _disposed = false;

  final HabitRepository _repo;
  late final StreamSubscription<HabitMutationEvent> _mutationSub;

  bool isLoading = true;
  String? error;

  List<Habit> _habits = [];
  Map<String, StreakResult> _streaks = {};

  // Cached derived values — recomputed once in _cacheMetrics() after each load
  // or mutation, NOT recalculated on every getter call.
  List<Habit> _cachedRankedHabits = [];
  double _cachedOverallCompletionRate = 0.0;
  int _cachedTotalCompletionsAllTime = 0;
  int _cachedLongestActiveStreak = 0;

  // Habits sorted by current streak (highest first) — pre-sorted, not re-sorted on every build.
  List<Habit> get rankedHabits => _cachedRankedHabits;

  StreakResult streakFor(String habitId) =>
      _streaks[habitId] ?? const StreakResult.empty();

  // Overall completion rate across all habits — pre-computed.
  double get overallCompletionRate => _cachedOverallCompletionRate;

  int get totalCompletionsAllTime => _cachedTotalCompletionsAllTime;

  int get longestActiveStreak => _cachedLongestActiveStreak;

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      await _fetchAll();
    } catch (e) {
      error = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // Silent refresh: reloads without showing the loading spinner.
  // Used when returning from HabitDetail or after a habit mutation.
  Future<void> silentRefresh() async {
    try {
      await _fetchAll();
    } catch (e) {
      error = e.toString();
    }
    notifyListeners();
  }

  Future<void> _fetchAll() async {
    _habits = await _repo.getActiveHabits();
    _streaks = await _repo.getAllStreaks();
    _cacheMetrics();
  }

  // Computes and caches all derived values in one pass.
  // Called after every load or mutation — never inside a getter.
  void _cacheMetrics() {
    // Sort habits by current streak descending.
    final sorted = List<Habit>.from(_habits);
    sorted.sort((a, b) =>
        (_streaks[b.id]?.currentStreak ?? 0)
            .compareTo(_streaks[a.id]?.currentStreak ?? 0));
    _cachedRankedHabits = sorted;

    // Compute overall completion rate.
    if (_habits.isEmpty) {
      _cachedOverallCompletionRate = 0.0;
    } else {
      final rates =
          _habits.map((h) => _streaks[h.id]?.completionRate ?? 0.0).toList();
      _cachedOverallCompletionRate = rates.reduce((a, b) => a + b) / rates.length;
    }

    // Total completions and longest streak — single fold pass.
    _cachedTotalCompletionsAllTime =
        _streaks.values.fold(0, (sum, s) => sum + s.totalCompletions);

    _cachedLongestActiveStreak =
        _streaks.values.fold(0, (max, s) => s.currentStreak > max ? s.currentStreak : max);
  }

  // Called when the repository broadcasts a mutation event.
  // Updates the specific habit's streak in-memory and recaches metrics.
  void _onMutation(HabitMutationEvent event) {
    if (_disposed) return;
    if (event.streak != null && _streaks.containsKey(event.habitId)) {
      _streaks[event.habitId] = event.streak!;
      _cacheMetrics();
      notifyListeners();
    } else if (event.streak == null) {
      // Habit-level change (create / archive / delete) — need a full refresh.
      // Guard against calling notifyListeners() after dispose().
      _fetchAll().then((_) { if (!_disposed) notifyListeners(); });
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _mutationSub.cancel();
    super.dispose();
  }
}

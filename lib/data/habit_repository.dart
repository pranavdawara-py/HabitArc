import 'dart:async';
import 'dart:convert';
import 'package:uuid/uuid.dart';
import '../core/database/habit_dao.dart';
import '../core/database/habit_log_dao.dart';
import '../core/utils/date_utils.dart';
import '../domain/models/habit.dart';
import '../domain/models/habit_log.dart';
import '../domain/models/streak_result.dart';
import '../domain/streak_engine/streak_engine.dart';

// Event broadcast whenever a habit or log is modified.
class HabitMutationEvent {
  const HabitMutationEvent({
    required this.habitId,
    this.log,
    this.streak,
  });

  final String habitId;
  final HabitLog? log;
  final StreakResult? streak;
}

// Coordinates habit storage and log updates between UI controllers and DAOs.
class HabitRepository {
  HabitRepository({
    HabitDao? habitDao,
    HabitLogDao? logDao,
  })  : _habitDao = habitDao ?? HabitDao(),
        _logDao = logDao ?? HabitLogDao();

  final HabitDao _habitDao;
  final HabitLogDao _logDao;
  final _uuid = const Uuid();

  final _mutations = StreamController<HabitMutationEvent>.broadcast();
  Stream<HabitMutationEvent> get mutations => _mutations.stream;

  Future<List<Habit>> getActiveHabits() => _habitDao.getActive();

  Future<Habit?> getHabitById(String id) => _habitDao.getById(id);

  Future<void> addHabit(Habit habit) async {
    await _habitDao.insert(habit);
    _mutations.add(HabitMutationEvent(habitId: habit.id));
  }

  Future<void> updateHabit(Habit habit) async {
    await _habitDao.update(habit);
    _mutations.add(HabitMutationEvent(habitId: habit.id));
  }

  Future<void> archiveHabit(String id) async {
    await _habitDao.archive(id);
    _mutations.add(HabitMutationEvent(habitId: id));
  }

  Future<void> deleteHabit(String id) async {
    await _habitDao.delete(id);
    _mutations.add(HabitMutationEvent(habitId: id));
  }

  String generateId() => _uuid.v4();

  Future<List<HabitLog>> getLogsForHabit(String habitId) =>
      _logDao.getForHabit(habitId);

  Future<HabitLog?> getLogForDate(String habitId, DateTime date) =>
      _logDao.getForHabitAndDate(habitId, dateKey(date));

  Future<Map<String, List<HabitLog>>> getAllLogsGrouped() =>
      _logDao.getAllGroupedByHabit();

  Future<List<HabitLog>> getLogsForDate(DateTime date) =>
      _logDao.getForDate(dateKey(date));

  // Records progress for a habit on a given date and notifies subscribers.
  Future<void> logProgress({
    required Habit habit,
    required DateTime date,
    required double value,
  }) async {
    final dk = dateKey(date);
    final existing = await _logDao.getForHabitAndDate(habit.id, dk);

    final isCompleted = value >= habit.effectiveTarget;

    final log = HabitLog(
      id: existing?.id ?? _uuid.v4(),
      habitId: habit.id,
      date: dk,
      value: value,
      isCompleted: isCompleted,
      note: existing?.note,
      updatedAt: DateTime.now(),
    );
    await _logDao.upsert(log);

    final allLogs = await _logDao.getForHabit(habit.id);
    final freshStreak = StreakEngine.compute(habit, allLogs, DateTime.now());
    _mutations.add(HabitMutationEvent(
      habitId: habit.id,
      log: log,
      streak: freshStreak,
    ));
  }

  Future<void> incrementLog(Habit habit, double delta) async {
    final existing = await getLogForDate(habit.id, DateTime.now());
    final newValue = (existing?.value ?? 0) + delta;
    await logProgress(habit: habit, date: DateTime.now(), value: newValue);
  }

  Future<void> updateNote(String habitId, DateTime date, String note) async {
    final dk = dateKey(date);
    final existing = await _logDao.getForHabitAndDate(habitId, dk);
    if (existing == null) return;
    await _logDao.upsert(existing.copyWith(note: note));
  }

  Future<StreakResult> getStreak(Habit habit) async {
    final logs = await _logDao.getForHabit(habit.id);
    return StreakEngine.compute(habit, logs, DateTime.now());
  }

  Future<Map<String, StreakResult>> getAllStreaks() async {
    final habits = await _habitDao.getActive();
    if (habits.isEmpty) return {};

    final allLogs = await _logDao.getAllGroupedByHabit();
    final now = DateTime.now();
    final results = <String, StreakResult>{};

    for (final habit in habits) {
      final logs = allLogs[habit.id] ?? [];
      results[habit.id] = StreakEngine.compute(habit, logs, now);
    }
    return results;
  }

  Future<String> exportDataJson() async {
    final habits = await _habitDao.getActive();
    final allLogs = await _logDao.getAllGroupedByHabit();
    final logsList = allLogs.values.expand((l) => l).toList();
    final data = {
      'version': 2,
      'exported_at': DateTime.now().toIso8601String(),
      'habits': habits.map((h) => h.toMap()).toList(),
      'logs': logsList.map((l) => l.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<int> importDataJson(String jsonString) async {
    final data = jsonDecode(jsonString) as Map<String, dynamic>;
    final rawHabits = (data['habits'] as List?) ?? [];
    final rawLogs = (data['logs'] as List?) ?? [];

    for (final hMap in rawHabits) {
      final habit = Habit.fromMap(Map<String, dynamic>.from(hMap as Map));
      await _habitDao.insert(habit);
    }
    for (final lMap in rawLogs) {
      final log = HabitLog.fromMap(Map<String, dynamic>.from(lMap as Map));
      await _logDao.upsert(log);
    }
    _mutations.add(const HabitMutationEvent(habitId: 'all'));
    return rawHabits.length;
  }

  void dispose() => _mutations.close();
}


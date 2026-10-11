import 'package:sqflite/sqflite.dart';
import '../../domain/models/habit_log.dart';
import 'db_helper.dart';

// All raw SQL operations for the habit_logs table.
class HabitLogDao {
  Future<Database> get _db => DbHelper.instance.db;

  // Inserts a new log or updates the existing one for the same (habit_id, date).
  Future<void> upsert(HabitLog log) async {
    final db = await _db;
    await db.insert(
      'habit_logs',
      log.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<HabitLog>> getForHabit(String habitId) async {
    final db = await _db;
    final rows = await db.query(
      'habit_logs',
      where: 'habit_id = ?',
      whereArgs: [habitId],
      orderBy: 'date ASC',
    );
    return rows.map(HabitLog.fromMap).toList();
  }

  // Returns all logs for a specific calendar date (used to build the Today
  // screen's log map in a single SQL query instead of N per-habit queries).
  Future<List<HabitLog>> getForDate(String dateKey) async {
    final db = await _db;
    final rows = await db.query(
      'habit_logs',
      where: 'date = ?',
      whereArgs: [dateKey],
    );
    return rows.map(HabitLog.fromMap).toList();
  }

  Future<HabitLog?> getForHabitAndDate(String habitId, String dateKey) async {
    final db = await _db;
    final rows = await db.query(
      'habit_logs',
      where: 'habit_id = ? AND date = ?',
      whereArgs: [habitId, dateKey],
    );
    return rows.isEmpty ? null : HabitLog.fromMap(rows.first);
  }

  // Returns ALL logs for EVERY habit in a single SQL query, grouped by habitId.
  // Used by HabitRepository.getAllStreaks() to avoid N per-habit round-trips.
  // With an index on (habit_id, date), this is extremely fast even with
  // thousands of log rows.
  Future<Map<String, List<HabitLog>>> getAllGroupedByHabit() async {
    final db = await _db;
    final rows = await db.query(
      'habit_logs',
      orderBy: 'habit_id ASC, date ASC',
    );
    final result = <String, List<HabitLog>>{};
    for (final row in rows) {
      final log = HabitLog.fromMap(row);
      result.putIfAbsent(log.habitId, () => []).add(log);
    }
    return result;
  }

  Future<void> delete(String id) async {
    final db = await _db;
    await db.delete('habit_logs', where: 'id = ?', whereArgs: [id]);
  }
}

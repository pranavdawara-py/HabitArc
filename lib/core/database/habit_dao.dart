import 'package:sqflite/sqflite.dart';
import '../../domain/models/habit.dart';
import 'db_helper.dart';

// All raw SQL operations for the habits table.
class HabitDao {
  Future<Database> get _db => DbHelper.instance.db;

  Future<void> insert(Habit habit) async {
    final db = await _db;
    await db.insert('habits', habit.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Habit>> getAll() async {
    final db = await _db;
    final rows = await db.query('habits', orderBy: 'created_at ASC');
    return rows.map(Habit.fromMap).toList();
  }

  Future<List<Habit>> getActive() async {
    final db = await _db;
    final rows = await db.query(
      'habits',
      where: 'is_archived = 0',
      orderBy: 'created_at ASC',
    );
    return rows.map(Habit.fromMap).toList();
  }

  Future<Habit?> getById(String id) async {
    final db = await _db;
    final rows = await db.query('habits', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Habit.fromMap(rows.first);
  }

  Future<void> update(Habit habit) async {
    final db = await _db;
    await db.update('habits', habit.toMap(),
        where: 'id = ?', whereArgs: [habit.id]);
  }

  Future<void> delete(String id) async {
    final db = await _db;
    await db.delete('habits', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> archive(String id) async {
    final db = await _db;
    await db.update(
      'habits',
      {'is_archived': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}

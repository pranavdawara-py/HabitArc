// "YYYY-MM-DD" string from a DateTime, used as the DB key for logs.
// Kept as a top-level function so any file can import just this one util.
String dateKey(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

// The output of the StreakEngine for a single habit.
// All fields are derived — nothing is stored in the DB.
class StreakResult {
  // Number of consecutive scheduled periods completed up to today
  final int currentStreak;

  // Highest consecutive run ever achieved (never decreases)
  final int longestStreak;

  // Completed scheduled days / total scheduled days elapsed (0.0 – 1.0)
  // Today is excluded from the denominator (day not yet over)
  final double completionRate;

  // Total number of days (or weeks for nPerWeek) ever marked as completed
  final int totalCompletions;

  const StreakResult({
    required this.currentStreak,
    required this.longestStreak,
    required this.completionRate,
    required this.totalCompletions,
  });

  // Convenience zero-state for habits with no logs yet
  const StreakResult.empty()
      : currentStreak = 0,
        longestStreak = 0,
        completionRate = 0.0,
        totalCompletions = 0;
}

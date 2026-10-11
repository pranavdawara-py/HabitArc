import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/habit_repository.dart';
import '../domain/habit_utils.dart';
import '../domain/models/habit.dart';
import '../domain/models/streak_result.dart';
import '../HabitForm/HabitForm.dart';
import 'CalendarHeatmap.dart';
import 'HabitDetailLogic.dart';

// HabitDetail screen — wraps HabitDetailLogic in a Provider and renders the UI.
// Navigator.push to this with the habitId.
class HabitDetail extends StatelessWidget {
  const HabitDetail({super.key, required this.habitId, this.repo});

  final String habitId;
  final HabitRepository? repo;

  @override
  Widget build(BuildContext context) {
    final repository = repo ?? context.read<HabitRepository>();
    return ChangeNotifierProvider(
      create: (_) => HabitDetailLogic(repository: repository, habitId: habitId)
        ..load(),
      child: const _HabitDetailView(),
    );
  }
}

class _HabitDetailView extends StatelessWidget {
  const _HabitDetailView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F4EF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F4EF),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back_ios_new,
            size: 18,
            color: Color(0xFF2E2A24),
          ),
        ),
        title: Consumer<HabitDetailLogic>(
          builder: (context, logic, _) => Text(
            logic.habit?.name ?? '',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF2E2A24),
            ),
          ),
        ),
        actions: [
          Consumer<HabitDetailLogic>(
            builder: (context, logic, _) {
              if (logic.habit == null) return const SizedBox.shrink();
              return IconButton(
                onPressed: () => _openEdit(context, logic),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: Color(0xFF8A8177),
                ),
              );
            },
          ),
        ],
      ),
      body: Consumer<HabitDetailLogic>(
        builder: (context, logic, _) {
          if (logic.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (logic.error != null) {
            return Center(child: Text(logic.error!));
          }
          final habit = logic.habit;
          if (habit == null) return const SizedBox.shrink();
          return _DetailBody(habit: habit, streak: logic.streak);
        },
      ),
    );
  }

  void _openEdit(BuildContext context, HabitDetailLogic logic) async {
    final habit = logic.habit;
    if (habit == null) return;
    final repo = context.read<HabitRepository>();

    final changed = await showHabitForm(
      context,
      repo,
      habit: habit,
    );
    if (changed) logic.load();
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.habit, required this.streak});

  final Habit habit;
  final StreakResult streak;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HabitMeta(habit: habit),
          const SizedBox(height: 20),
          _StatsRow(
            currentStreak: streak.currentStreak,
            longestStreak: streak.longestStreak,
            completionRate: streak.completionRate,
            totalCompletions: streak.totalCompletions,
          ),
          const SizedBox(height: 24),
          const _SectionLabel(label: 'History'),
          const SizedBox(height: 12),
          const _CalendarCard(),
          const SizedBox(height: 8),
          const Text(
            'Tap any past day to edit the log.',
            style: TextStyle(fontSize: 12, color: Color(0xFF8A8177)),
          ),
        ],
      ),
    );
  }
}

class _HabitMeta extends StatelessWidget {
  const _HabitMeta({required this.habit});
  final Habit habit;

  String get _scheduleText {
    switch (habit.scheduleType) {
      case ScheduleType.daily:
        return 'Every day';
      case ScheduleType.specificDays:
        const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        return habit.scheduleDays.map((d) => days[d - 1]).join(', ');
      case ScheduleType.nPerWeek:
        return '${habit.targetFrequency}× per week';
      case ScheduleType.nPerMonth:
        return '${habit.targetFrequency}× per month';
      case ScheduleType.nPerYear:
        return '${habit.targetFrequency}× per year';
    }
  }

  String get _targetText {
    switch (habit.type) {
      case HabitType.yesNo:
        return habit.dailyCount > 1
            ? 'Goal: ${habit.dailyCount}× per day'
            : 'Goal: Once per day';
      case HabitType.countable:
        return habit.dailyCount > 1
            ? 'Goal: ${habit.targetValue.toInt()} ${habit.unit ?? ''} (${habit.dailyCount}× / day)'
            : 'Goal: ${habit.targetValue.toInt()} ${habit.unit ?? ''}';
      case HabitType.timed:
        return habit.dailyCount > 1
            ? 'Goal: ${formatDurationSeconds(habit.targetValue.toInt())} (${habit.dailyCount}× / day)'
            : 'Goal: ${formatDurationSeconds(habit.targetValue.toInt())}';
    }
  }

  String _fmtTime(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final period = h < 12 ? 'AM' : 'PM';
    final hour = h % 12 == 0 ? 12 : h % 12;
    final min = m == 0 ? '' : ':${m.toString().padLeft(2, '0')}';
    return '$hour$min $period';
  }

  String get _reminderText {
    if (habit.timePreference == TimePreference.flexible ||
        habit.reminderTime == null) {
      return 'Reminder: Flexible';
    }
    final isAlarm = habit.reminderType == ReminderType.alarm;
    final timeStr = habit.timePreference == TimePreference.range &&
            habit.reminderTimeEnd != null
        ? '${_fmtTime(habit.reminderTime!)} – ${_fmtTime(habit.reminderTimeEnd!)}'
        : _fmtTime(habit.reminderTime!);
    return isAlarm ? 'Alarm: $timeStr' : 'Notification: $timeStr';
  }

  @override
  Widget build(BuildContext context) {
    final isAlarm = habit.reminderType == ReminderType.alarm &&
        habit.timePreference != TimePreference.flexible &&
        habit.reminderTime != null;

    return Row(
      children: [
        Text(habit.icon ?? '✅', style: const TextStyle(fontSize: 28)),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _scheduleText,
              style: const TextStyle(fontSize: 13, color: Color(0xFF8A8177)),
            ),
            Text(
              _targetText,
              style: const TextStyle(fontSize: 13, color: Color(0xFF8A8177)),
            ),
            Text(
              _reminderText,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isAlarm ? FontWeight.w600 : FontWeight.normal,
                color: isAlarm
                    ? const Color(0xFFC05621)
                    : const Color(0xFF8A8177),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.currentStreak,
    required this.longestStreak,
    required this.completionRate,
    required this.totalCompletions,
  });

  final int currentStreak;
  final int longestStreak;
  final double completionRate;
  final int totalCompletions;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StatCard(label: 'Streak', value: '🔥 $currentStreak'),
        const SizedBox(width: 10),
        _StatCard(label: 'Best', value: '⭐ $longestStreak'),
        const SizedBox(width: 10),
        _StatCard(
            label: 'Rate',
            value: '${(completionRate * 100).toInt()}%'),
        const SizedBox(width: 10),
        _StatCard(label: 'Total', value: '$totalCompletions'),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFEAE5DF)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: Color(0xFF2E2A24),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Color(0xFF8A8177)),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalendarCard extends StatelessWidget {
  const _CalendarCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEAE5DF)),
      ),
      child: const CalendarHeatmap(),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: Color(0xFF8A8177),
      ),
    );
  }
}

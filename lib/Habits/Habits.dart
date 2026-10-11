import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/habit_utils.dart';
import '../domain/models/habit.dart';
import '../HabitDetail/HabitDetail.dart';
import 'HabitsLogic.dart';

enum _TimeSlot { all, morning, afternoon, evening, night }

// Returns which time slot a habit's reminder time falls into.
_TimeSlot _slotFor(String? hhmm) {
  if (hhmm == null) return _TimeSlot.all;
  final parts = hhmm.split(':');
  if (parts.length < 2) return _TimeSlot.all;
  final hour = int.tryParse(parts[0]) ?? 0;
  if (hour >= 4 && hour < 12) return _TimeSlot.morning;
  if (hour >= 12 && hour < 17) return _TimeSlot.afternoon;
  if (hour >= 17 && hour < 19) return _TimeSlot.evening;
  return _TimeSlot.night; // 19:00 – 03:59
}

List<Habit> _filterBySlot(List<Habit> habits, _TimeSlot slot) {
  if (slot == _TimeSlot.all) return habits;
  return habits.where((h) => _slotFor(h.reminderTime) == slot).toList();
}

// Displays active habits in list view or weekly progress grid.
class Habits extends StatefulWidget {
  const Habits({super.key});

  @override
  State<Habits> createState() => _HabitsState();
}

class _HabitsState extends State<Habits> with AutomaticKeepAliveClientMixin {
  bool _showWeeklyGrid = false;
  _TimeSlot _activeSlot = _TimeSlot.all;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HabitsLogic>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F4EF),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'My Habits',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF2E2A24),
                          ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: _showWeeklyGrid
                          ? const Color(0xFFD9EDE2)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: IconButton(
                      icon: Icon(
                        _showWeeklyGrid
                            ? Icons.view_list_rounded
                            : Icons.grid_view_rounded,
                        color: _showWeeklyGrid
                            ? const Color(0xFF4A8C64)
                            : const Color(0xFF8A8177),
                      ),
                      tooltip: _showWeeklyGrid ? 'List view' : 'Week view',
                      onPressed: () =>
                          setState(() => _showWeeklyGrid = !_showWeeklyGrid),
                    ),
                  ),
                ],
              ),
            ),

            _TimeFilterChips(
              activeSlot: _activeSlot,
              onSlotChanged: (s) => setState(() => _activeSlot = s),
            ),

            Expanded(
              child: Consumer<HabitsLogic>(
                builder: (context, logic, _) {
                  if (logic.isLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (logic.habits.isEmpty) return const _EmptyState();

                  final filtered = _filterBySlot(logic.habits, _activeSlot);
                  if (filtered.isEmpty) return const _EmptyFilterState();

                  if (_showWeeklyGrid) {
                    return _WeeklyGridView(logic: logic, filtered: filtered);
                  }
                  return _HabitList(logic: logic, habits: filtered);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HabitList extends StatelessWidget {
  const _HabitList({required this.logic, required this.habits});
  final HabitsLogic logic;
  final List<Habit> habits;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => context.read<HabitsLogic>().load(),
      color: const Color(0xFF7BAE8E),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
        itemCount: habits.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final habit = habits[i];
          final streak = logic.streakFor(habit.id);
          return _HabitRow(
            habit: habit,
            streak: streak.currentStreak,
            completionRate: streak.completionRate,
            onTap: () => _navigateToDetail(context, habit.id),
          );
        },
      ),
    );
  }
}

class _WeeklyGridView extends StatelessWidget {
  const _WeeklyGridView({required this.logic, required this.filtered});
  final HabitsLogic logic;
  final List<Habit> filtered;

  @override
  Widget build(BuildContext context) {
    final week = logic.currentWeek;
    const dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return RefreshIndicator(
      onRefresh: () async => context.read<HabitsLogic>().load(),
      color: const Color(0xFF7BAE8E),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                const Expanded(
                  flex: 3,
                  child: Text(
                    'HABIT',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF8A8177),
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                ...List.generate(7, (i) {
                  final isToday = i < week.length &&
                      week[i].weekday == DateTime.now().weekday &&
                      week[i].day == DateTime.now().day;
                  return Expanded(
                    child: Center(
                      child: Text(
                        dayLabels[i],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              isToday ? FontWeight.w800 : FontWeight.w600,
                          color: isToday
                              ? const Color(0xFF4A8C64)
                              : const Color(0xFF8A8177),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          ...filtered.map(
            (habit) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _WeeklyHabitRow(
                habit: habit,
                week: week,
                logic: logic,
                onTap: () => _navigateToDetail(context, habit.id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyHabitRow extends StatelessWidget {
  const _WeeklyHabitRow({
    required this.habit,
    required this.week,
    required this.logic,
    required this.onTap,
  });

  final Habit habit;
  final List<DateTime> week;
  final HabitsLogic logic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEAE5DF)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  Text(
                    habit.icon ?? '✅',
                    style: const TextStyle(fontSize: 18),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      habit.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2E2A24),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ...week.map((date) {
                final scheduled = isEligibleOn(habit, date);
                final log = logic.logFor(habit.id, date);
                final done = log?.isCompleted ?? false;
                final isToday = date.weekday == DateTime.now().weekday &&
                    date.day == DateTime.now().day;

                // On unscheduled days with no log, show blank space instead of
                // a faint circle so the user doesn't confuse it with a missed day.
                if (!scheduled && !done) {
                  return const Expanded(
                    child: Center(child: SizedBox(width: 14, height: 14)),
                  );
                }

                Color dotColor;
                if (done) {
                  dotColor = const Color(0xFF7BAE8E);
                } else if (isToday) {
                  dotColor = const Color(0xFFFFD180);
                } else {
                  dotColor = const Color(0xFFFFB3B3);
                }

                return Expanded(
                  child: Center(
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                        border: isToday && !done
                            ? Border.all(color: const Color(0xFF7BAE8E), width: 1.5)
                            : null,
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

Future<void> _navigateToDetail(BuildContext context, String habitId) async {
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => HabitDetail(habitId: habitId)),
  );
  if (context.mounted) {
    context.read<HabitsLogic>().silentRefresh();
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({
    required this.habit,
    required this.streak,
    required this.completionRate,
    required this.onTap,
  });

  final Habit habit;
  final int streak;
  final double completionRate;
  final VoidCallback onTap;

  String get _scheduleLabel {
    final freq = habit.dailyCount > 1 ? ' (${habit.dailyCount}×/day)' : '';
    switch (habit.scheduleType) {
      case ScheduleType.daily:
        return 'Daily$freq';
      case ScheduleType.specificDays:
        const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        return '${habit.scheduleDays.map((d) => days[d - 1]).join(', ')}$freq';
      case ScheduleType.nPerWeek:
        return '${habit.targetFrequency}\u00D7 / week$freq';
      case ScheduleType.nPerMonth:
        return '${habit.targetFrequency}\u00D7 / month$freq';
      case ScheduleType.nPerYear:
        return '${habit.targetFrequency}\u00D7 / year$freq';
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

  String get _timeLabel {
    if (habit.timePreference == TimePreference.flexible ||
        habit.reminderTime == null) {
      return 'Flexible';
    }
    final isAlarm = habit.reminderType == ReminderType.alarm;
    final timeStr = habit.timePreference == TimePreference.range &&
            habit.reminderTimeEnd != null
        ? '${_fmtTime(habit.reminderTime!)} – ${_fmtTime(habit.reminderTimeEnd!)}'
        : _fmtTime(habit.reminderTime!);
    return isAlarm ? '$timeStr (Alarm)' : timeStr;
  }

  @override
  Widget build(BuildContext context) {
    final isAlarm = habit.reminderType == ReminderType.alarm;
    final isFlex = habit.timePreference == TimePreference.flexible ||
        habit.reminderTime == null;
    final icon = isFlex
        ? Icons.schedule_outlined
        : (isAlarm ? Icons.alarm : Icons.notifications_active_outlined);
    final tagColor = isAlarm ? const Color(0xFFC05621) : const Color(0xFFB0A89E);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEAE5DF)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Text(habit.icon ?? '✅', style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    habit.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: Color(0xFF2E2A24),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _scheduleLabel,
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF8A8177)),
                  ),
                  const SizedBox(height: 1),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 12, color: tagColor),
                      const SizedBox(width: 3),
                      Text(
                        _timeLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: tagColor,
                          fontWeight: isAlarm ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '🔥 $streak',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Color(0xFFD97B45),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${(completionRate * 100).toInt()}%',
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF8A8177)),
                ),
              ],
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right,
                size: 18, color: Color(0xFFD0C8BF)),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🌱', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          Text(
            'No habits yet',
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(color: const Color(0xFF8A8177)),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap + to create your first one',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: const Color(0xFFB0A89E)),
          ),
        ],
      ),
    );
  }
}

class _EmptyFilterState extends StatelessWidget {
  const _EmptyFilterState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🔍', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 12),
          Text(
            'No habits for this time slot',
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(color: const Color(0xFF8A8177)),
          ),
        ],
      ),
    );
  }
}

class _TimeFilterChips extends StatelessWidget {
  const _TimeFilterChips({
    required this.activeSlot,
    required this.onSlotChanged,
  });
  final _TimeSlot activeSlot;
  final ValueChanged<_TimeSlot> onSlotChanged;

  static const _labels = {
    _TimeSlot.all: 'All',
    _TimeSlot.morning: '🌅 Morning',
    _TimeSlot.afternoon: '☀️ Afternoon',
    _TimeSlot.evening: '🌇 Evening',
    _TimeSlot.night: '🌙 Night',
  };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: _TimeSlot.values.map((slot) {
          final selected = slot == activeSlot;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(_labels[slot]!),
              selected: selected,
              onSelected: (_) => onSlotChanged(slot),
              selectedColor: const Color(0xFFD9EDE2),
              checkmarkColor: const Color(0xFF4A8C64),
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected
                    ? const Color(0xFF2E2A24)
                    : const Color(0xFF8A8177),
              ),
              backgroundColor: const Color(0xFFF7F4EF),
              side: BorderSide(
                color: selected
                    ? const Color(0xFF7BAE8E)
                    : const Color(0xFFD0C8BF),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
          );
        }).toList(),
      ),
    );
  }
}

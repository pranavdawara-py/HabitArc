import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/habit_utils.dart';
import '../domain/models/habit.dart';
import '../domain/models/habit_log.dart';
import 'CalendarLogic.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CalendarLogic>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F4EF),
      body: SafeArea(
        child: Selector<CalendarLogic, (bool, String?)>(
          selector: (_, l) => (l.isLoading, l.error),
          builder: (context, state, _) {
            final (isLoading, error) = state;
            if (isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (error != null) {
              return Center(
                child: Text('Error: $error',
                    style: const TextStyle(color: Colors.red)),
              );
            }
            return const _CalendarBody();
          },
        ),
      ),
    );
  }
}

class _CalendarBody extends StatelessWidget {
  const _CalendarBody();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _MonthHeader(),
        _WeekdayLabels(),
        const _MonthGrid(),
        const Divider(height: 1, color: Color(0xFFE4DDD5)),
        const Expanded(child: _SelectedDayPanel()),
      ],
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader();

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  @override
  Widget build(BuildContext context) {
    return Selector<CalendarLogic, (DateTime, bool)>(
      selector: (_, l) => (l.selectedMonth, l.isCurrentMonthSelected),
      builder: (context, data, _) {
        final (month, isCurrent) = data;
        final logic = context.read<CalendarLogic>();
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                color: const Color(0xFF8A8177),
                onPressed: logic.goToPreviousMonth,
              ),
              Expanded(
                child: Text(
                  '${_months[month.month - 1]} ${month.year}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF2E2A24),
                      ),
                ),
              ),
              if (!isCurrent)
                TextButton(
                  onPressed: logic.jumpToToday,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF7BAE8E),
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('Today',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              IconButton(
                icon: const Icon(
                  Icons.chevron_right,
                  color: Color(0xFF8A8177),
                ),
                onPressed: logic.goToNextMonth,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WeekdayLabels extends StatelessWidget {
  _WeekdayLabels();

  final _labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: _labels
            .map((d) => Expanded(
                  child: Center(
                    child: Text(
                      d,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF8A8177),
                      ),
                    ),
                  ),
                ))
            .toList(),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid();

  @override
  Widget build(BuildContext context) {
    return Selector<CalendarLogic, DateTime>(
      selector: (_, l) => l.selectedMonth,
      builder: (context, month, _) {
        final days = _buildDays(month);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1.0,
            ),
            itemCount: days.length,
            itemBuilder: (context, i) {
              final date = days[i];
              if (date == null) return const SizedBox.shrink();
              return _DayCell(date: date);
            },
          ),
        );
      },
    );
  }

  // Returns 7 columns per row with null placeholders for empty start/end cells.
  List<DateTime?> _buildDays(DateTime month) {
    final firstDay = DateTime(month.year, month.month, 1);
    final leadingEmpties = firstDay.weekday - 1;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;

    final cells = <DateTime?>[];
    for (var i = 0; i < leadingEmpties; i++) {
      cells.add(null);
    }
    for (var d = 1; d <= daysInMonth; d++) {
      cells.add(DateTime(month.year, month.month, d));
    }
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return cells;
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final logic = context.read<CalendarLogic>();
    return Selector<CalendarLogic, (DayStatus, bool, bool)>(
      selector: (_, l) => (
        l.statusForDate(date),
        l.selectedDate == date,
        _isToday(date),
      ),
      builder: (context, data, _) {
        final (status, isSelected, isToday) = data;
        final now = DateTime.now();
        final isFuture = date.isAfter(DateTime(now.year, now.month, now.day));

        Color? fillColor;
        if (status == DayStatus.green) fillColor = const Color(0xFFD9EDE2);
        if (status == DayStatus.red) fillColor = const Color(0xFFFFE5E5);

        Color borderColor = Colors.transparent;
        if (isSelected) borderColor = const Color(0xFF7BAE8E);
        if (isToday && !isSelected) borderColor = const Color(0xFF7BAE8E);

        return GestureDetector(
          onTap: () => logic.selectDate(date),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF7BAE8E) : fillColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor, width: 1.5),
            ),
            child: Center(
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight:
                      isToday || isSelected ? FontWeight.w700 : FontWeight.w400,
                  color: isSelected
                      ? Colors.white
                      : isFuture
                          ? const Color(0xFFD0C8BF)
                          : const Color(0xFF2E2A24),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }
}

class _SelectedDayPanel extends StatelessWidget {
  const _SelectedDayPanel();

  @override
  Widget build(BuildContext context) {
    return Selector<CalendarLogic, DateTime?>(
      selector: (_, l) => l.selectedDate,
      builder: (context, selectedDate, _) {
        if (selectedDate == null) {
          return const _NoDaySelected();
        }
        return _DayHabitList(date: selectedDate);
      },
    );
  }
}

class _NoDaySelected extends StatelessWidget {
  const _NoDaySelected();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFFEAE5DF).withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.calendar_today_outlined,
              size: 24,
              color: Color(0xFF8A8177),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Tap a day to see habits',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF8A8177),
                ),
          ),
        ],
      ),
    );
  }
}

class _DayHabitList extends StatelessWidget {
  const _DayHabitList({required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final logic = context.read<CalendarLogic>();
    final habits = logic.habitsForDate(date);
    final now = DateTime.now();
    final isToday = date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
    final isFuture = date.isAfter(DateTime(now.year, now.month, now.day));
    final canEdit = !isFuture;

    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];

    final doneCount = habits.where((h) => h.log?.isCompleted ?? false).length;
    final dayLabel = isToday
        ? 'Today'
        : '${days[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dayLabel,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF2E2A24),
                          ),
                    ),
                    if (habits.isNotEmpty)
                      Text(
                        '$doneCount of ${habits.length} done',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF8A8177),
                            ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (habits.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(
              child: Text(
                'No habits scheduled',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF8A8177),
                    ),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: habits.length,
              itemBuilder: (context, i) {
                final item = habits[i];
                return _DayHabitRow(
                  habitWithLog: item,
                  date: date,
                  canEdit: canEdit,
                );
              },
            ),
          ),
      ],
    );
  }
}

class _DayHabitRow extends StatelessWidget {
  const _DayHabitRow({
    required this.habitWithLog,
    required this.date,
    required this.canEdit,
  });
  final HabitWithLog habitWithLog;
  final DateTime date;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final habit = habitWithLog.habit;
    final log = habitWithLog.log;
    final isDone = log?.isCompleted ?? false;
    final logic = context.read<CalendarLogic>();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDone ? const Color(0xFFEEF7F1) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDone ? const Color(0xFF7BAE8E) : const Color(0xFFEAE5DF),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Text(
            habit.icon ?? _habitTypeIcon(habit.type),
            style: const TextStyle(fontSize: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  habit.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDone
                        ? const Color(0xFF7BAE8E)
                        : const Color(0xFF2E2A24),
                    decoration: isDone ? TextDecoration.lineThrough : null,
                    decorationColor: const Color(0xFF7BAE8E),
                  ),
                ),
                if (log != null) ...[
                  if (habit.type == HabitType.yesNo && habit.dailyCount > 1)
                    Text(
                      '${log.value.toInt()} / ${habit.dailyCount} times',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF8A8177)),
                    )
                  else if (habit.type == HabitType.countable)
                    Text(
                      '${log.value.toInt()} / ${habit.effectiveTarget.toInt()} ${habit.unit ?? ''}',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF8A8177)),
                    )
                  else if (habit.type == HabitType.timed)
                    Text(
                      '${formatDurationSeconds(log.value.toInt())} / ${formatDurationSeconds(habit.effectiveTarget.toInt())}',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF8A8177)),
                    ),
                ],
              ],
            ),
          ),
          if (canEdit)
            GestureDetector(
              onTap: () => _toggle(context, logic, habit, log),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isDone ? const Color(0xFF7BAE8E) : Colors.transparent,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDone
                        ? const Color(0xFF7BAE8E)
                        : const Color(0xFFD0C8BF),
                    width: 2,
                  ),
                ),
                child: isDone
                    ? const Icon(Icons.check, size: 18, color: Colors.white)
                    : null,
              ),
            )
          else
            const Icon(Icons.lock_outline,
                size: 16, color: Color(0xFFD0C8BF)),
        ],
      ),
    );
  }

  void _toggle(BuildContext context, CalendarLogic logic, Habit habit, HabitLog? log) {
    final isDone = log?.isCompleted ?? false;
    final newVal = isDone ? 0.0 : habit.effectiveTarget;
    logic.logForDate(habit, date, newVal);
  }
}

String _habitTypeIcon(HabitType type) {
  switch (type) {
    case HabitType.yesNo:
      return '✅';
    case HabitType.countable:
      return '🔢';
    case HabitType.timed:
      return '⏱️';
  }
}

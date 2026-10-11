import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/utils/date_utils.dart';
import '../domain/habit_utils.dart';
import '../domain/models/habit.dart';
import '../domain/models/habit_log.dart';
import 'HabitDetailLogic.dart';

// Monthly calendar heatmap widget.
// Each day box is colored based on the habit's log for that day.
class CalendarHeatmap extends StatelessWidget {
  const CalendarHeatmap({super.key});

  @override
  Widget build(BuildContext context) {
    final logic = context.watch<HabitDetailLogic>();
    final habit = logic.habit;
    if (habit == null) return const SizedBox.shrink();

    final month = logic.calendarMonth;
    final today = DateTime.now();

    return Column(
      children: [
        _MonthHeader(
          month: month,
          canGoForward: logic.canGoForward,
          onPreviousMonth: logic.goToPreviousMonth,
          onNextMonth: logic.goToNextMonth,
        ),
        const SizedBox(height: 8),
        const _WeekdayLabels(),
        const SizedBox(height: 4),
        _DayGrid(
          month: month,
          today: today,
          habit: habit,
          effectiveStart: effectiveStartDate(habit),
          logForDate: logic.logForDate,
          onUpdatePastLog: logic.updatePastLog,
        ),
      ],
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.canGoForward,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  final DateTime month;
  final bool canGoForward;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onPreviousMonth,
          icon: const Icon(Icons.chevron_left, color: Color(0xFF8A8177)),
          visualDensity: VisualDensity.compact,
        ),
        Expanded(
          child: Text(
            '${_months[month.month - 1]} ${month.year}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: Color(0xFF2E2A24),
            ),
          ),
        ),
        IconButton(
          onPressed: canGoForward ? onNextMonth : null,
          icon: Icon(
            Icons.chevron_right,
            color: canGoForward
                ? const Color(0xFF8A8177)
                : const Color(0xFFD0C8BF),
          ),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

class _WeekdayLabels extends StatelessWidget {
  const _WeekdayLabels();

  static const _labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: _labels.map((l) {
        return Expanded(
          child: Center(
            child: Text(
              l,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF8A8177),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _DayGrid extends StatelessWidget {
  const _DayGrid({
    required this.month,
    required this.today,
    required this.habit,
    required this.effectiveStart,
    required this.logForDate,
    required this.onUpdatePastLog,
  });

  final DateTime month;
  final DateTime today;
  final Habit habit;
  final DateTime effectiveStart;
  final HabitLog? Function(String) logForDate;
  final void Function(DateTime, double) onUpdatePastLog;

  @override
  Widget build(BuildContext context) {
    // First day of the month (Mon=1)
    final firstDay = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // Offset: how many empty cells before day 1 (0-indexed Mon)
    final startOffset = (firstDay.weekday - 1) % 7;

    final totalCells = startOffset + daysInMonth;
    final rows = (totalCells / 7).ceil();

    return Column(
      children: List.generate(rows, (row) {
        return Row(
          children: List.generate(7, (col) {
            final cellIndex = row * 7 + col;
            final dayNum = cellIndex - startOffset + 1;

            if (dayNum < 1 || dayNum > daysInMonth) {
              return const Expanded(child: SizedBox(height: 38));
            }

            final date = DateTime(month.year, month.month, dayNum);
            final isToday = dateKey(date) == dateKey(today);
            final isFuture = date.isAfter(today);
            // Days before the habit existed cannot be tapped or shown as missed.
            final isBeforeStart = date.isBefore(effectiveStart);
            final log = logForDate(dateKey(date));
            final isScheduled = _isScheduled(habit, date);
            final isEditable = !isFuture && !isBeforeStart;

            return Expanded(
              child: Padding(
                padding: const EdgeInsets.all(2.5),
                child: GestureDetector(
                  onTap: isEditable
                      ? () => _openEditSheet(context, habit, date, log, onUpdatePastLog)
                      : null,
                  child: _DayCell(
                    dayNum: dayNum,
                    log: log,
                    isToday: isToday,
                    isFuture: isFuture,
                    isBeforeStart: isBeforeStart,
                    isScheduled: isScheduled,
                    targetValue: habit.effectiveTarget,
                  ),
                ),
              ),
            );
          }),
        );
      }),
    );
  }

  bool _isScheduled(Habit habit, DateTime day) {
    switch (habit.scheduleType) {
      case ScheduleType.daily:
        return true;
      case ScheduleType.specificDays:
        return habit.scheduleDays.contains(day.weekday);
      case ScheduleType.nPerWeek:
      case ScheduleType.nPerMonth:
      case ScheduleType.nPerYear:
        return true;
    }
  }

  void _openEditSheet(
    BuildContext context,
    Habit habit,
    DateTime date,
    HabitLog? existingLog,
    void Function(DateTime, double) onSave,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EditPastLogSheet(
        habit: habit,
        date: date,
        existingLog: existingLog,
        onSave: (value) => onSave(date, value),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.dayNum,
    required this.log,
    required this.isToday,
    required this.isFuture,
    required this.isBeforeStart,
    required this.isScheduled,
    required this.targetValue,
  });

  final int dayNum;
  final HabitLog? log;
  final bool isToday;
  final bool isFuture;
  final bool isBeforeStart;
  final bool isScheduled;
  final double targetValue;

  Color get _bgColor {
    if (isFuture) return Colors.transparent;
    // Always honour an existing log, even on days before effectiveStartDate —
    // the user explicitly recorded it from the calendar edit sheet.
    if (log != null && log!.isCompleted) return const Color(0xFF7BAE8E);
    if (log != null && !log!.isCompleted) return const Color(0xFFD4EAD0);
    // No log for this day.
    if (isBeforeStart) return Colors.transparent;
    if (!isScheduled) return const Color(0xFFF7F4EF);
    return const Color(0xFFEAE5DF); // scheduled but missed
  }

  @override
  Widget build(BuildContext context) {
    final isInactive = isFuture || isBeforeStart;
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: _bgColor,
        borderRadius: BorderRadius.circular(6),
        border: isToday
            ? Border.all(color: const Color(0xFF7BAE8E), width: 2)
            : null,
      ),
      child: Center(
        child: Text(
          '$dayNum',
          style: TextStyle(
            fontSize: 11,
            fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
            color: log?.isCompleted == true
                ? Colors.white
                : isInactive
                    ? const Color(0xFFD0C8BF)
                    : const Color(0xFF4A4540),
          ),
        ),
      ),
    );
  }
}

class EditPastLogSheet extends StatefulWidget {
  const EditPastLogSheet({
    super.key,
    required this.habit,
    required this.date,
    required this.existingLog,
    required this.onSave,
  });

  final Habit habit;
  final DateTime date;
  final HabitLog? existingLog;
  final ValueChanged<double> onSave;

  @override
  State<EditPastLogSheet> createState() => _EditPastLogSheetState();
}

class _EditPastLogSheetState extends State<EditPastLogSheet> {
  late TextEditingController _controller;
  late TextEditingController _hCtrl;
  late TextEditingController _mCtrl;
  late TextEditingController _sCtrl;

  @override
  void initState() {
    super.initState();
    final existing = (widget.existingLog?.value ?? 0).toInt();
    _controller = TextEditingController(
      text: widget.existingLog?.value != null
          ? '${widget.existingLog!.value.toInt()}'
          : '',
    );
    final h = existing ~/ 3600;
    final m = (existing % 3600) ~/ 60;
    final s = existing % 60;
    _hCtrl = TextEditingController(text: h > 0 ? '$h' : '');
    _mCtrl = TextEditingController(text: m > 0 ? '$m' : '');
    _sCtrl = TextEditingController(text: s > 0 ? '$s' : '');
  }

  @override
  void dispose() {
    _controller.dispose();
    _hCtrl.dispose();
    _mCtrl.dispose();
    _sCtrl.dispose();
    super.dispose();
  }

  String get _dateLabel {
    final d = widget.date;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[d.month - 1]} ${d.day}';
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final habit = widget.habit;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xFFF7F4EF),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${habit.name} — $_dateLabel',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: Color(0xFF2E2A24),
            ),
          ),
          const SizedBox(height: 16),
          if (habit.type == HabitType.yesNo && habit.dailyCount == 1)
            _YesNoToggle(
              isDone: widget.existingLog?.isCompleted ?? false,
              onSave: (done) {
                widget.onSave(done ? 1.0 : 0.0);
                Navigator.pop(context);
              },
            )
          else if (habit.type == HabitType.timed)
            Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _hCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Hrs', hintText: '0'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _mCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Min', hintText: '0'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _sCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Sec', hintText: '0'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      final h = int.tryParse(_hCtrl.text.trim()) ?? 0;
                      final m = int.tryParse(_mCtrl.text.trim()) ?? 0;
                      final s = int.tryParse(_sCtrl.text.trim()) ?? 0;
                      widget.onSave((h * 3600 + m * 60 + s).toDouble());
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7BAE8E),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Save'),
                  ),
                ),
              ],
            )
          else
            _ValueEntry(
              controller: _controller,
              unit: habit.type == HabitType.yesNo
                  ? 'times'
                  : (habit.unit ?? ''),
              onSave: () {
                final v = double.tryParse(_controller.text);
                if (v != null) {
                  widget.onSave(v);
                  Navigator.pop(context);
                }
              },
            ),
        ],
      ),
    );
  }
}


class _YesNoToggle extends StatefulWidget {
  const _YesNoToggle({required this.isDone, required this.onSave});
  final bool isDone;
  final ValueChanged<bool> onSave;

  @override
  State<_YesNoToggle> createState() => _YesNoToggleState();
}

class _YesNoToggleState extends State<_YesNoToggle> {
  late bool _isDone;

  @override
  void initState() {
    super.initState();
    _isDone = widget.isDone;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            const Text('Did it?', style: TextStyle(fontSize: 15)),
            const Spacer(),
            Switch(
              value: _isDone,
              activeThumbColor: const Color(0xFF7BAE8E),
              onChanged: (v) => setState(() => _isDone = v),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => widget.onSave(_isDone),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7BAE8E),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Save'),
          ),
        ),
      ],
    );
  }
}

class _ValueEntry extends StatelessWidget {
  const _ValueEntry({
    required this.controller,
    required this.unit,
    required this.onSave,
  });
  final TextEditingController controller;
  final String unit;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              suffixText: unit,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFEAE5DF)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:
                    const BorderSide(color: Color(0xFF7BAE8E), width: 1.5),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
        ),
        const SizedBox(width: 12),
        ElevatedButton(
          onPressed: onSave,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF7BAE8E),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

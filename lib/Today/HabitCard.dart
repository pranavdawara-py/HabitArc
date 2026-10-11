import 'package:flutter/material.dart';
import '../domain/habit_utils.dart';
import '../domain/models/habit.dart';
import '../domain/models/habit_log.dart';
import '../domain/models/streak_result.dart';

// A card representing one habit on the Today screen.
// Has three visual modes: yes/no, countable, and timed.
class HabitCard extends StatelessWidget {
  const HabitCard({
    super.key,
    required this.habit,
    required this.log,
    required this.streak,
    this.onToggle,
    this.onStep,
    this.onManualEntry,
    this.onNameTap,
  });

  final Habit habit;
  final HabitLog? log;
  final StreakResult streak;
  // Null when viewing a future date — all interactions are disabled.
  final VoidCallback? onToggle;
  final ValueChanged<double>? onStep;
  final ValueChanged<double>? onManualEntry;
  // Tapping the habit name / icon navigates to HabitDetail.
  final VoidCallback? onNameTap;

  bool get _isDone => log?.isCompleted ?? false;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: _isDone ? const Color(0xFFEEF7F1) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isDone
              ? const Color(0xFF7BAE8E)
              : const Color(0xFFEAE5DF),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            GestureDetector(
              onTap: onNameTap,
              child: _StreakBadge(streak: streak.currentStreak),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: onNameTap,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      habit.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: _isDone
                            ? const Color(0xFF7BAE8E)
                            : const Color(0xFF2E2A24),
                        decoration:
                            _isDone ? TextDecoration.lineThrough : null,
                        decorationColor: const Color(0xFF7BAE8E),
                      ),
                    ),
                    const SizedBox(height: 3),
                    _TimeBadge(habit: habit),
                    const SizedBox(height: 2),
                    _ProgressLabel(habit: habit, log: log),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            _ActionArea(
              habit: habit,
              log: log,
              isDone: _isDone,
              onToggle: onToggle,
              onStep: onStep,
              onManualEntry: onManualEntry,
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakBadge extends StatelessWidget {
  const _StreakBadge({required this.streak});
  final int streak;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text('🔥', style: TextStyle(fontSize: 18)),
        Text(
          '$streak',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFFD97B45),
          ),
        ),
      ],
    );
  }
}

// Shows the habit's scheduled time inline: a fixed time like "6:00 AM",
// a range like "7:00 – 9:00 AM", or "Flexible" when no time is set.
class _TimeBadge extends StatelessWidget {
  const _TimeBadge({required this.habit});
  final Habit habit;

  String _fmt(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final period = h < 12 ? 'AM' : 'PM';
    final hour = h % 12 == 0 ? 12 : h % 12;
    final min = m == 0 ? '' : ':${m.toString().padLeft(2, '0')}';
    return '$hour$min $period';
  }

  @override
  Widget build(BuildContext context) {
    final String label;
    final IconData icon;
    final isAlarm = habit.reminderType == ReminderType.alarm;

    if (habit.timePreference == TimePreference.flexible ||
        habit.reminderTime == null) {
      label = 'Flexible';
      icon = Icons.schedule_outlined;
    } else if (habit.timePreference == TimePreference.range &&
        habit.reminderTimeEnd != null) {
      label = '${_fmt(habit.reminderTime!)} – ${_fmt(habit.reminderTimeEnd!)}${isAlarm ? ' (Alarm)' : ''}';
      icon = isAlarm ? Icons.alarm : Icons.notifications_active_outlined;
    } else {
      label = '${_fmt(habit.reminderTime!)}${isAlarm ? ' (Alarm)' : ''}';
      icon = isAlarm ? Icons.alarm : Icons.notifications_active_outlined;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: isAlarm ? const Color(0xFFC05621) : const Color(0xFFB0A89E)),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: isAlarm ? const Color(0xFFC05621) : const Color(0xFFB0A89E),
            fontWeight: isAlarm ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ],
    );
  }
}

class _ProgressLabel extends StatelessWidget {
  const _ProgressLabel({required this.habit, required this.log});
  final Habit habit;
  final HabitLog? log;

  @override
  Widget build(BuildContext context) {
    final value = log?.value ?? 0;

    return switch (habit.type) {
      HabitType.yesNo => habit.dailyCount > 1
          ? Text(
              '${value.toInt()} / ${habit.dailyCount} times',
              style: const TextStyle(fontSize: 12, color: Color(0xFF8A8177)),
            )
          : const SizedBox.shrink(),
      HabitType.countable => Text(
          habit.dailyCount > 1
              ? '${value.toInt()} / ${habit.effectiveTarget.toInt()} ${habit.unit ?? ''} (${habit.dailyCount}× ${habit.targetValue.toInt()})'
              : '${value.toInt()} / ${habit.targetValue.toInt()} ${habit.unit ?? ''}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF8A8177)),
        ),
      HabitType.timed => Text(
          habit.dailyCount > 1
              ? '${formatDurationSeconds(value.toInt())} / ${formatDurationSeconds(habit.effectiveTarget.toInt())} (${habit.dailyCount}× ${formatDurationSeconds(habit.targetValue.toInt())})'
              : '${formatDurationSeconds(value.toInt())} / ${formatDurationSeconds(habit.targetValue.toInt())}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF8A8177)),
        ),
    };
  }
}

class _ActionArea extends StatelessWidget {
  const _ActionArea({
    required this.habit,
    required this.log,
    required this.isDone,
    required this.onToggle,
    required this.onStep,
    required this.onManualEntry,
  });

  final Habit habit;
  final HabitLog? log;
  final bool isDone;
  final VoidCallback? onToggle;
  final ValueChanged<double>? onStep;
  final ValueChanged<double>? onManualEntry;

  @override
  Widget build(BuildContext context) {
    return switch (habit.type) {
      HabitType.yesNo => habit.dailyCount > 1
          ? _MultiCheckButton(
              habit: habit,
              log: log,
              isDone: isDone,
              onTap: onToggle,
              onStep: onStep,
            )
          : _CheckButton(isDone: isDone, onTap: onToggle),
      HabitType.countable => _StepperButtons(
          habit: habit,
          log: log,
          onStep: onStep,
          onManualEntry: onManualEntry,
        ),
      HabitType.timed => _TimedButtons(
          habit: habit,
          log: log,
          onStep: onStep,
          onManualEntry: onManualEntry,
        ),
    };
  }
}

class _MultiCheckButton extends StatelessWidget {
  const _MultiCheckButton({
    required this.habit,
    required this.log,
    required this.isDone,
    required this.onTap,
    required this.onStep,
  });

  final Habit habit;
  final HabitLog? log;
  final bool isDone;
  final VoidCallback? onTap;
  final ValueChanged<double>? onStep;

  @override
  Widget build(BuildContext context) {
    final current = (log?.value ?? 0).toInt();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (current > 0)
          GestureDetector(
            onTap: onStep == null ? null : () => onStep!(-1),
            child: Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F4EF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.remove, size: 16, color: Color(0xFF8A8177)),
            ),
          ),
        GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isDone ? const Color(0xFF7BAE8E) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDone
                    ? const Color(0xFF7BAE8E)
                    : const Color(0xFFD0C8BF),
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isDone)
                  const Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: Icon(Icons.check, size: 16, color: Colors.white),
                  ),
                Text(
                  '$current / ${habit.dailyCount}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isDone ? Colors.white : const Color(0xFF2E2A24),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckButton extends StatelessWidget {
  const _CheckButton({required this.isDone, required this.onTap});
  final bool isDone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 36,
        height: 36,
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
            ? const Icon(Icons.check, size: 20, color: Colors.white)
            : null,
      ),
    );
  }
}


class _StepperButtons extends StatelessWidget {
  const _StepperButtons({
    required this.habit,
    required this.log,
    required this.onStep,
    required this.onManualEntry,
  });

  final Habit habit;
  final HabitLog? log;
  final ValueChanged<double>? onStep;
  final ValueChanged<double>? onManualEntry;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepBtn(icon: Icons.remove, onTap: onStep == null ? null : () => onStep!(-1)),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: onManualEntry == null ? null : () => _showManualEntry(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F4EF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${(log?.value ?? 0).toInt()}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: Color(0xFF2E2A24),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        _StepBtn(icon: Icons.add, onTap: onStep == null ? null : () => onStep!(1)),
      ],
    );
  }

  void _showManualEntry(BuildContext context) {
    final controller =
        TextEditingController(text: '${(log?.value ?? 0).toInt()}');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(habit.name),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            suffixText: habit.unit ?? '',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final v = double.tryParse(controller.text);
              if (v != null) onManualEntry!(v);
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _TimedButtons extends StatefulWidget {
  const _TimedButtons({
    required this.habit,
    required this.log,
    required this.onStep,
    required this.onManualEntry,
  });

  final Habit habit;
  final HabitLog? log;
  final ValueChanged<double>? onStep;
  final ValueChanged<double>? onManualEntry;

  @override
  State<_TimedButtons> createState() => _TimedButtonsState();
}

class _TimedButtonsState extends State<_TimedButtons> {
  bool _running = false;
  DateTime? _startedAt;

  void _toggleStopwatch() {
    if (widget.onStep == null) return; // disabled for future dates
    if (_running) {
      final elapsed = DateTime.now().difference(_startedAt!).inSeconds;
      widget.onStep!(elapsed.toDouble());
    }
    setState(() {
      _running = !_running;
      _startedAt = _running ? DateTime.now() : null;
    });
  }

  void _showManualEntry(BuildContext context) {
    if (widget.onManualEntry == null) return; // disabled for future dates
    final totalSec = (widget.log?.value ?? 0).toInt();
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    final hCtrl = TextEditingController(text: h > 0 ? '$h' : '');
    final mCtrl = TextEditingController(text: m > 0 ? '$m' : '');
    final sCtrl = TextEditingController(text: s > 0 ? '$s' : '');

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(widget.habit.name),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: hCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Hrs', hintText: '0'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: mCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Min', hintText: '0'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: sCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Sec', hintText: '0'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final hours = int.tryParse(hCtrl.text.trim()) ?? 0;
              final mins = int.tryParse(mCtrl.text.trim()) ?? 0;
              final secs = int.tryParse(sCtrl.text.trim()) ?? 0;
              final total = (hours * 3600 + mins * 60 + secs).toDouble();
              widget.onManualEntry!(total);
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => _showManualEntry(context),
          child: const Icon(
            Icons.edit_outlined,
            size: 20,
            color: Color(0xFF8A8177),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: _toggleStopwatch,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: _running
                  ? const Color(0xFFD97B45)
                  : const Color(0xFF7BAE8E),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _running ? 'Stop' : 'Start',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: onTap == null
              ? const Color(0xFFEEEAE5)
              : const Color(0xFFF7F4EF),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          size: 18,
          color: onTap == null
              ? const Color(0xFFB0A89E)
              : const Color(0xFF2E2A24),
        ),
      ),
    );
  }
}

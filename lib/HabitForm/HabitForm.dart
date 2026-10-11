import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/habit_repository.dart';
import '../domain/models/habit.dart';
import 'HabitFormLogic.dart';
import 'ScheduleSelector.dart';

// Opens the HabitForm as a scrollable bottom sheet.
// Pass an existing [habit] to open in edit mode.
Future<bool> showHabitForm(
  BuildContext context,
  HabitRepository repo, {
  Habit? habit,
}) async {
  return await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ChangeNotifierProvider(
          create: (_) {
            final logic = HabitFormLogic(repository: repo);
            if (habit != null) logic.initFromHabit(habit);
            return logic;
          },
          child: const HabitForm(),
        ),
      ) ??
      false;
}

// Bottom sheet for creating or editing a habit.
class HabitForm extends StatelessWidget {
  const HabitForm({super.key});

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFFF7F4EF),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Column(
          children: [
            const _DragHandle(),
            Selector<HabitFormLogic, (bool, bool)>(
              selector: (_, l) => (l.isSaving, l.isEditing),
              builder: (context, data, child) {
                final logic = context.read<HabitFormLogic>();
                return _FormHeader(logic: logic);
              },
            ),
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  _NameFieldConnected(),
                  const SizedBox(height: 20),
                  const _SectionLabel(label: 'What to track'),
                  Selector<HabitFormLogic, HabitType>(
                    selector: (_, l) => l.type,
                    builder: (context, type, _) {
                      final logic = context.read<HabitFormLogic>();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _TypeSelector(logic: logic),
                          if (type != HabitType.yesNo) ...[
                            const SizedBox(height: 16),
                            _TargetRow(logic: logic),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  const _SectionLabel(label: 'Schedule'),
                  const ScheduleSelector(),
                  const SizedBox(height: 20),
                  const _SectionLabel(label: 'Times per day'),
                  Selector<HabitFormLogic, int>(
                    selector: (_, l) => l.dailyCount,
                    builder: (context, count, _) {
                      final logic = context.read<HabitFormLogic>();
                      return _DailyCountSelector(logic: logic);
                    },
                  ),
                  const SizedBox(height: 20),
                  const _SectionLabel(label: 'Reminder'),
                  Selector<HabitFormLogic, TimePreference>(
                    selector: (_, l) => l.timePreference,
                    builder: (context, pref, _) {
                      final logic = context.read<HabitFormLogic>();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _TimePreferenceSelector(logic: logic),
                          if (pref != TimePreference.flexible) ...[
                            const SizedBox(height: 12),
                            _ReminderTimeRow(logic: logic),
                            const SizedBox(height: 12),
                            _ReminderTypeSelector(logic: logic),
                          ],
                        ],
                      );
                    },
                  ),

                  // Error text rebuilds only when error changes.
                  Selector<HabitFormLogic, String?>(
                    selector: (_, l) => l.error,
                    builder: (context, err, _) => err != null
                        ? Column(children: [
                            const SizedBox(height: 12),
                            _ErrorText(message: err),
                          ])
                        : const SizedBox.shrink(),
                  ),

                  const SizedBox(height: 24),

                  // Save button rebuilds only when isSaving or isEditing changes.
                  Selector<HabitFormLogic, (bool, bool)>(
                    selector: (_, l) => (l.isSaving, l.isEditing),
                    builder: (context, data, child) {
                      final logic = context.read<HabitFormLogic>();
                      return _SaveButton(logic: logic);
                    },
                  ),

                  // Danger row only shown in edit mode — rebuilds only on isEditing.
                  Selector<HabitFormLogic, bool>(
                    selector: (_, l) => l.isEditing,
                    builder: (context, isEditing, _) {
                      if (!isEditing) return const SizedBox.shrink();
                      final logic = context.read<HabitFormLogic>();
                      return Column(children: [
                        const SizedBox(height: 12),
                        _DangerRow(logic: logic),
                      ]);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DragHandle extends StatelessWidget {
  const _DragHandle();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: const Color(0xFFD0C8BF),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

class _FormHeader extends StatelessWidget {
  const _FormHeader({required this.logic});
  final HabitFormLogic logic;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Text(
            logic.isEditing ? 'Edit Habit' : 'New Habit',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF2E2A24),
                ),
          ),
          const Spacer(),
          // Icon picker — rebuilds only when icon changes.
          Selector<HabitFormLogic, String>(
            selector: (_, l) => l.icon,
            builder: (context, icon, _) => GestureDetector(
              onTap: () => _pickIcon(context, logic),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF7F1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(icon, style: const TextStyle(fontSize: 22)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _pickIcon(BuildContext context, HabitFormLogic logic) {
    const icons = [
      '✅','🏃','📚','💧','🧘','🎵','💊','🥗','🌿','💪',
      '🎯','⭐','🔥','🌙','☀️','✏️','🧹','🛌','🚴','🍎',
    ];
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: GridView.count(
          crossAxisCount: 5,
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: icons.map((e) => GestureDetector(
            onTap: () {
              logic.setIcon(e);
              Navigator.pop(context);
            },
            child: Center(child: Text(e, style: const TextStyle(fontSize: 28))),
          )).toList(),
        ),
      ),
    );
  }
}

class _NameFieldConnected extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final logic = context.read<HabitFormLogic>();
    return TextField(
      controller: logic.nameController,
      decoration: _inputDecoration('Habit name'),
      textCapitalization: TextCapitalization.sentences,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF8A8177),
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _TypeSelector extends StatelessWidget {
  const _TypeSelector({required this.logic});
  final HabitFormLogic logic;

  @override
  Widget build(BuildContext context) {
    const options = [
      (label: 'Yes / No', value: HabitType.yesNo),
      (label: 'Countable', value: HabitType.countable),
      (label: 'Timed', value: HabitType.timed),
    ];
    return Row(
      children: options.map((opt) {
        final selected = logic.type == opt.value;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => logic.setType(opt.value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFF7BAE8E)
                      : const Color(0xFFF0EBE4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    opt.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : const Color(0xFF8A8177),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _TargetRow extends StatelessWidget {
  const _TargetRow({required this.logic});
  final HabitFormLogic logic;

  @override
  Widget build(BuildContext context) {
    if (logic.type == HabitType.timed) {
      return Row(
        children: [
          Expanded(
            child: TextField(
              keyboardType: TextInputType.number,
              decoration: _inputDecoration('Hours', hint: '0'),
              controller: logic.timedHoursCtrl,
              onChanged: (_) => logic.updateTimedTarget(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              keyboardType: TextInputType.number,
              decoration: _inputDecoration('Minutes', hint: '0'),
              controller: logic.timedMinsCtrl,
              onChanged: (_) => logic.updateTimedTarget(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              keyboardType: TextInputType.number,
              decoration: _inputDecoration('Seconds', hint: '0'),
              controller: logic.timedSecsCtrl,
              onChanged: (_) => logic.updateTimedTarget(),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: TextField(
            keyboardType: TextInputType.number,
            decoration: _inputDecoration('Target'),
            controller: logic.targetController,
            onChanged: (v) {
              final n = double.tryParse(v);
              if (n != null) logic.setTargetValue(n);
            },
          ),
        ),
        if (logic.type == HabitType.countable) ...[
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              decoration: _inputDecoration('Unit', hint: 'pages, km, glasses…'),
              controller: logic.unitController,
              onChanged: logic.setUnit,
            ),
          ),
        ],
      ],
    );
  }
}

class _DailyCountSelector extends StatelessWidget {
  const _DailyCountSelector({required this.logic});
  final HabitFormLogic logic;

  @override
  Widget build(BuildContext context) {
    const quickOptions = [1, 2, 3, 4];
    return Row(
      children: [
        ...quickOptions.map((n) {
          final selected = logic.dailyCount == n;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => logic.setDailyCount(n),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFF7BAE8E) : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFF7BAE8E)
                        : const Color(0xFFEAE5DF),
                  ),
                ),
                child: Text(
                  '${n}x',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : const Color(0xFF2E2A24),
                  ),
                ),
              ),
            ),
          );
        }),
        const Spacer(),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFEAE5DF)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.remove, size: 16),
                visualDensity: VisualDensity.compact,
                onPressed: logic.dailyCount > 1
                    ? () => logic.setDailyCount(logic.dailyCount - 1)
                    : null,
              ),
              Text(
                '${logic.dailyCount}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 16),
                visualDensity: VisualDensity.compact,
                onPressed: () => logic.setDailyCount(logic.dailyCount + 1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}


class _TimePreferenceSelector extends StatelessWidget {
  const _TimePreferenceSelector({required this.logic});
  final HabitFormLogic logic;

  @override
  Widget build(BuildContext context) {
    const options = [
      (label: 'Flexible', value: TimePreference.flexible),
      (label: 'Fixed time', value: TimePreference.fixed),
      (label: 'Time range', value: TimePreference.range),
    ];
    return Wrap(
      spacing: 8,
      children: options.map((opt) {
        final selected = logic.timePreference == opt.value;
        return ChoiceChip(
          label: Text(opt.label),
          selected: selected,
          selectedColor: const Color(0xFFD9EDE2),
          onSelected: (_) => logic.setTimePreference(opt.value),
        );
      }).toList(),
    );
  }
}

class _ReminderTimeRow extends StatelessWidget {
  const _ReminderTimeRow({required this.logic});
  final HabitFormLogic logic;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _TimePicker(
          label: logic.timePreference == TimePreference.range ? 'From' : 'Time',
          value: logic.reminderTime,
          onPicked: (t) => logic.setReminderTime(_formatTime(t)),
        ),
        if (logic.timePreference == TimePreference.range) ...[
          const SizedBox(width: 12),
          _TimePicker(
            label: 'To',
            value: logic.reminderTimeEnd,
            onPicked: (t) => logic.setReminderTimeEnd(_formatTime(t)),
          ),
        ],
      ],
    );
  }

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _TimePicker extends StatelessWidget {
  const _TimePicker({
    required this.label,
    required this.value,
    required this.onPicked,
  });

  final String label;
  final String? value;
  final ValueChanged<TimeOfDay> onPicked;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.now(),
        );
        if (picked != null) onPicked(picked);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFEAE5DF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.access_time, size: 16, color: Color(0xFF8A8177)),
            const SizedBox(width: 6),
            Text(
              value ?? '$label…',
              style: TextStyle(
                fontSize: 13,
                color: value != null
                    ? const Color(0xFF2E2A24)
                    : const Color(0xFF8A8177),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderTypeSelector extends StatelessWidget {
  const _ReminderTypeSelector({required this.logic});
  final HabitFormLogic logic;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _ReminderOption(
          label: 'Notification',
          subtitle: 'Gentle banner',
          icon: Icons.notifications_outlined,
          selected: logic.reminderType == ReminderType.notification,
          onTap: () => logic.setReminderType(ReminderType.notification),
        ),
        const SizedBox(width: 10),
        _ReminderOption(
          label: 'Alarm',
          subtitle: 'Loud, on lock screen',
          icon: Icons.alarm,
          selected: logic.reminderType == ReminderType.alarm,
          onTap: () => logic.setReminderType(ReminderType.alarm),
        ),
      ],
    );
  }
}

class _ReminderOption extends StatelessWidget {
  const _ReminderOption({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEEF7F1) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? const Color(0xFF7BAE8E)
                  : const Color(0xFFEAE5DF),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Icon(icon,
                  size: 20,
                  color: selected
                      ? const Color(0xFF7BAE8E)
                      : const Color(0xFF8A8177)),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF8A8177))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.logic});
  final HabitFormLogic logic;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: logic.isSaving
            ? null
            : () async {
                final ok = await logic.save();
                if (ok && context.mounted) Navigator.pop(context, true);
              },
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF7BAE8E),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: logic.isSaving
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            : Text(
                logic.isEditing ? 'Save changes' : 'Add habit',
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 15),
              ),
      ),
    );
  }
}

class _DangerRow extends StatelessWidget {
  const _DangerRow({required this.logic});
  final HabitFormLogic logic;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () async {
              await logic.archive();
              if (context.mounted) Navigator.pop(context, true);
            },
            icon: const Icon(Icons.archive_outlined, size: 16),
            label: const Text('Archive'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF8A8177),
              side: const BorderSide(color: Color(0xFFD0C8BF)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () async {
              final confirmed = await _confirmDelete(context);
              if (confirmed) {
                await logic.delete();
                if (context.mounted) Navigator.pop(context, true);
              }
            },
            icon: const Icon(Icons.delete_outline, size: 16),
            label: const Text('Delete'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              side: const BorderSide(color: Color(0xFFFFCDD2)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      ],
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Delete habit?'),
            content: const Text(
                'This will delete the habit and all its history permanently.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Delete',
                      style: TextStyle(color: Colors.red))),
            ],
          ),
        ) ??
        false;
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBEE),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(message,
          style: const TextStyle(color: Colors.red, fontSize: 13)),
    );
  }
}

InputDecoration _inputDecoration(String label, {String? hint}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFEAE5DF)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFEAE5DF)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFF7BAE8E), width: 1.5),
    ),
    labelStyle: const TextStyle(color: Color(0xFF8A8177)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  );
}

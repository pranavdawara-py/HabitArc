import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/models/habit.dart';
import 'HabitFormLogic.dart';

// Day-picker pill row + n-times stepper for HabitForm.
// Reads and writes through HabitFormLogic — no local state.
class ScheduleSelector extends StatelessWidget {
  const ScheduleSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final logic = context.watch<HabitFormLogic>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ScheduleTypeRow(logic: logic),
        const SizedBox(height: 12),
        if (logic.scheduleType == ScheduleType.specificDays)
          _DayPills(logic: logic),
        if (logic.scheduleType == ScheduleType.nPerWeek ||
            logic.scheduleType == ScheduleType.nPerMonth ||
            logic.scheduleType == ScheduleType.nPerYear)
          _FrequencyStepper(logic: logic),
      ],
    );
  }
}

class _ScheduleTypeRow extends StatelessWidget {
  const _ScheduleTypeRow({required this.logic});
  final HabitFormLogic logic;

  static const _options = [
    (label: 'Daily', value: ScheduleType.daily),
    (label: 'Specific days', value: ScheduleType.specificDays),
    (label: 'Per week', value: ScheduleType.nPerWeek),
    (label: 'Per month', value: ScheduleType.nPerMonth),
    (label: 'Per year', value: ScheduleType.nPerYear),
  ];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _options.map((opt) {
        final selected = logic.scheduleType == opt.value;
        return ChoiceChip(
          label: Text(opt.label),
          selected: selected,
          selectedColor: const Color(0xFFD9EDE2),
          onSelected: (_) => logic.setScheduleType(opt.value),
        );
      }).toList(),
    );
  }
}

class _DayPills extends StatelessWidget {
  const _DayPills({required this.logic});
  final HabitFormLogic logic;

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _dayValues = [1, 2, 3, 4, 5, 6, 7];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(7, (i) {
        final day = _dayValues[i];
        final selected = logic.scheduleDays.contains(day);
        return Padding(
          padding: const EdgeInsets.only(right: 6),
          child: GestureDetector(
            onTap: () => logic.toggleDay(day),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFF7BAE8E)
                    : const Color(0xFFF0EBE4),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  _dayLabels[i],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : const Color(0xFF8A8177),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _FrequencyStepper extends StatelessWidget {
  const _FrequencyStepper({required this.logic});
  final HabitFormLogic logic;

  String get _suffix => switch (logic.scheduleType) {
        ScheduleType.nPerWeek => 'times/week',
        ScheduleType.nPerMonth => 'times/month',
        ScheduleType.nPerYear => 'times/year',
        _ => 'times',
      };

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StepBtn(
          icon: Icons.remove,
          onTap: () {
            if (logic.targetFrequency > 1) {
              logic.setTargetFrequency(logic.targetFrequency - 1);
            }
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            '${logic.targetFrequency} $_suffix',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: Color(0xFF2E2A24),
            ),
          ),
        ),
        _StepBtn(
          icon: Icons.add,
          onTap: () => logic.setTargetFrequency(logic.targetFrequency + 1),
        ),
      ],
    );
  }
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: const Color(0xFFF0EBE4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 18, color: const Color(0xFF2E2A24)),
      ),
    );
  }
}

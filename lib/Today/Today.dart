import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/models/habit.dart';
import '../HabitDetail/HabitDetail.dart';
import 'HabitCard.dart';
import 'TodayLogic.dart';

enum _TimeSlot { all, morning, afternoon, evening, night }

class Today extends StatefulWidget {
  const Today({super.key});
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  _TimeSlot _activeSlot = _TimeSlot.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TodayLogic>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F4EF),
      body: SafeArea(
        child: Selector<TodayLogic, (bool, String?)>(
          selector: (_, l) => (l.isLoading, l.error),
          builder: (context, state, _) {
            final (isLoading, error) = state;
            if (isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (error != null) {
              return _ErrorView(message: error);
            }
            return _DailyBody(
              activeSlot: _activeSlot,
              onSlotChanged: (s) => setState(() => _activeSlot = s),
            );
          },
        ),
      ),
    );
  }
}

class _DailyBody extends StatelessWidget {
  const _DailyBody({required this.activeSlot, required this.onSlotChanged});
  final _TimeSlot activeSlot;
  final ValueChanged<_TimeSlot> onSlotChanged;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: _DayNavSelector()),
        const SliverToBoxAdapter(child: _SummarySelector()),
        SliverToBoxAdapter(
          child: _TimeFilterSelector(
            activeSlot: activeSlot,
            onSlotChanged: onSlotChanged,
          ),
        ),
        const _FutureBanner(),
        _PendingHabitsSelector(activeSlot: activeSlot),
        _CompletedHabitsSelector(activeSlot: activeSlot),
        Selector<TodayLogic, int>(
          selector: (_, l) => l.totalToday,
          builder: (context, total, _) => total == 0
              ? const SliverToBoxAdapter(child: _EmptyState())
              : const SliverToBoxAdapter(child: SizedBox.shrink()),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }
}

class _DayNavSelector extends StatelessWidget {
  const _DayNavSelector();

  @override
  Widget build(BuildContext context) {
    return Selector<TodayLogic, (String, bool, bool)>(
      selector: (_, l) => (l.dateLabel, l.isViewingFuture, l.isViewingToday),
      builder: (context, data, _) {
        final (label, isFuture, isToday) = data;
        final logic = context.read<TodayLogic>();
        return _DayNav(
          label: label,
          isViewingFuture: isFuture,
          isViewingToday: isToday,
          onPrev: logic.goToPreviousDay,
          onNext: logic.goToNextDay,
          onToday: isToday ? null : logic.goToToday,
        );
      },
    );
  }
}

class _DayNav extends StatelessWidget {
  const _DayNav({
    required this.label,
    required this.isViewingFuture,
    required this.isViewingToday,
    required this.onPrev,
    required this.onNext,
    required this.onToday,
  });

  final String label;
  final bool isViewingFuture;
  final bool isViewingToday;
  final VoidCallback onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            color: const Color(0xFF8A8177),
            onPressed: onPrev,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF2E2A24),
                      ),
                ),
                if (!isViewingToday)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: OutlinedButton.icon(
                      onPressed: onToday,
                      icon: const Icon(Icons.today_rounded, size: 13),
                      label: const Text('Back to Today'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF4A8C64),
                        backgroundColor: const Color(0xFFEEF7F1),
                        side: const BorderSide(color: Color(0xFF7BAE8E), width: 1),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.chevron_right,
              color: Color(0xFF8A8177),
            ),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _SummarySelector extends StatelessWidget {
  const _SummarySelector();

  @override
  Widget build(BuildContext context) {
    return Selector<TodayLogic, (int, int)>(
      selector: (_, l) => (l.doneToday, l.totalToday),
      builder: (context, data, _) {
        final (done, total) = data;
        return _SummaryHeader(done: done, total: total);
      },
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.done, required this.total});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            total == 0 ? 'No habits' : '$done of $total done',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF2E2A24),
                ),
          ),
          const SizedBox(height: 10),
          _ProgressBar(done: done, total: total),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.done, required this.total});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final fraction = total == 0 ? 0.0 : done / total;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: fraction,
        minHeight: 6,
        backgroundColor: const Color(0xFFE4DDD5),
        valueColor: const AlwaysStoppedAnimation(Color(0xFF7BAE8E)),
      ),
    );
  }
}

class _TimeFilterSelector extends StatelessWidget {
  const _TimeFilterSelector({
    required this.activeSlot,
    required this.onSlotChanged,
  });
  final _TimeSlot activeSlot;
  final ValueChanged<_TimeSlot> onSlotChanged;

  @override
  Widget build(BuildContext context) {
    return Selector<TodayLogic, List<Habit>>(
      selector: (_, l) => l.pendingHabits + l.completedHabits,
      shouldRebuild: (prev, next) => prev.length != next.length,
      builder: (context, habits, _) {
        final hasTimedHabits = habits.any((h) => h.reminderTime != null);
        if (!hasTimedHabits) return const SizedBox.shrink();
        return _TimeFilterChips(
          activeSlot: activeSlot,
          onSlotChanged: onSlotChanged,
        );
      },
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

class _FutureBanner extends StatelessWidget {
  const _FutureBanner();

  @override
  Widget build(BuildContext context) {
    return Selector<TodayLogic, bool>(
      selector: (_, l) => l.isViewingFuture,
      builder: (context, isFuture, _) {
        if (!isFuture) return const SliverToBoxAdapter(child: SizedBox.shrink());
        return SliverToBoxAdapter(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFFD54F)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline,
                    size: 16, color: Color(0xFFF9A825)),
                const SizedBox(width: 8),
                Text(
                  'Preview only — future dates are read-only',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6D5700),
                      ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PendingHabitsSelector extends StatelessWidget {
  const _PendingHabitsSelector({required this.activeSlot});
  final _TimeSlot activeSlot;

  @override
  Widget build(BuildContext context) {
    return Selector<TodayLogic, List<Habit>>(
      selector: (_, l) => l.pendingHabits,
      shouldRebuild: (prev, next) {
        if (prev.length != next.length) return true;
        for (var i = 0; i < prev.length; i++) {
          if (prev[i].id != next[i].id) return true;
        }
        return false;
      },
      builder: (context, habits, _) {
        final filtered = _filterBySlot(habits, activeSlot);
        if (filtered.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
        return SliverMainAxisGroup(slivers: [
          const _SectionLabel(label: 'To do'),
          _HabitList(habits: filtered),
        ]);
      },
    );
  }
}

class _CompletedHabitsSelector extends StatelessWidget {
  const _CompletedHabitsSelector({required this.activeSlot});
  final _TimeSlot activeSlot;

  @override
  Widget build(BuildContext context) {
    return Selector<TodayLogic, List<Habit>>(
      selector: (_, l) => l.completedHabits,
      shouldRebuild: (prev, next) {
        if (prev.length != next.length) return true;
        for (var i = 0; i < prev.length; i++) {
          if (prev[i].id != next[i].id) return true;
        }
        return false;
      },
      builder: (context, habits, _) {
        final filtered = _filterBySlot(habits, activeSlot);
        if (filtered.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
        return SliverMainAxisGroup(slivers: [
          const _SectionLabel(label: 'Completed'),
          _HabitList(habits: filtered),
        ]);
      },
    );
  }
}

List<Habit> _filterBySlot(List<Habit> habits, _TimeSlot slot) {
  if (slot == _TimeSlot.all) return habits;
  return habits.where((h) => _slotFor(h.reminderTime) == slot).toList();
}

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

class _HabitList extends StatelessWidget {
  const _HabitList({required this.habits});
  final List<Habit> habits;

  @override
  Widget build(BuildContext context) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final habit = habits[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            child: RepaintBoundary(
              child: _HabitCardSelector(habit: habit),
            ),
          );
        },
        childCount: habits.length,
      ),
    );
  }
}

class _HabitCardSelector extends StatelessWidget {
  const _HabitCardSelector({required this.habit});
  final Habit habit;

  @override
  Widget build(BuildContext context) {
    final logic = context.read<TodayLogic>();
    return Selector<TodayLogic, HabitCardState>(
      selector: (_, l) => l.cardStateFor(habit),
      builder: (context, state, _) {
        final disabled = state.isInteractionDisabled;
        return HabitCard(
          habit: state.habit,
          log: state.log,
          streak: state.streak,
          // Future dates are read-only
          onToggle: disabled ? null : () => logic.toggleYesNo(habit),
          onStep: disabled ? null : (delta) => logic.stepValue(habit, delta),
          onManualEntry:
              disabled ? null : (value) => logic.setExactValue(habit, value),
          onNameTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => HabitDetail(habitId: habit.id),
              ),
            );
            if (context.mounted) {
              context.read<TodayLogic>().silentRefresh();
            }
          },
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
        child: Text(
          label.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: const Color(0xFF8A8177),
                letterSpacing: 1.2,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          const Text('🌿', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          Text(
            'No habits for this day',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: const Color(0xFF8A8177),
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap + to add one',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFFB0A89E),
                ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Something went wrong:\n$message',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.red),
        ),
      ),
    );
  }
}

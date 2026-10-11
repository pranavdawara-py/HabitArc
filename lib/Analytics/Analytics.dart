import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../data/habit_repository.dart';
import '../domain/models/habit.dart';
import '../HabitDetail/HabitDetail.dart';
import 'AnalyticsLogic.dart';

// Analytics tab — overall stats and per-habit streak ranking.
class Analytics extends StatefulWidget {
  const Analytics({super.key});

  @override
  State<Analytics> createState() => _AnalyticsState();
}

class _AnalyticsState extends State<Analytics>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AnalyticsLogic>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F4EF),
      body: SafeArea(
        child: Consumer<AnalyticsLogic>(
          builder: (context, logic, _) {
            if (logic.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (logic.error != null) {
              return Center(child: Text(logic.error!));
            }
            return _AnalyticsBody(logic: logic);
          },
        ),
      ),
    );
  }
}

class _AnalyticsBody extends StatelessWidget {
  const _AnalyticsBody({required this.logic});
  final AnalyticsLogic logic;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Analytics',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2E2A24),
                  ),
            ),
            const _BackupButton(),
          ],
        ),
        const SizedBox(height: 20),
        _OverviewCards(
          overallCompletionRate: logic.overallCompletionRate,
          longestActiveStreak: logic.longestActiveStreak,
          totalCompletionsAllTime: logic.totalCompletionsAllTime,
        ),
        const SizedBox(height: 28),
        const _SectionLabel(label: 'Streak rankings'),
        const SizedBox(height: 12),
        if (logic.rankedHabits.isEmpty)
          const _EmptyState()
        else
          ...logic.rankedHabits.map(
            (h) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _RankedHabitRow(
                habit: h,
                streak: logic.streakFor(h.id),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => HabitDetail(habitId: h.id),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _OverviewCards extends StatelessWidget {
  const _OverviewCards({
    required this.overallCompletionRate,
    required this.longestActiveStreak,
    required this.totalCompletionsAllTime,
  });

  final double overallCompletionRate;
  final int longestActiveStreak;
  final int totalCompletionsAllTime;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _BigStatCard(
          label: 'Overall rate',
          value: '${(overallCompletionRate * 100).toInt()}%',
          icon: '📈',
          color: const Color(0xFFEEF7F1),
        ),
        const SizedBox(width: 10),
        _BigStatCard(
          label: 'Best streak',
          value: '🔥 $longestActiveStreak',
          icon: '🏆',
          color: const Color(0xFFFFF3E8),
        ),
        const SizedBox(width: 10),
        _BigStatCard(
          label: 'All completions',
          value: '$totalCompletionsAllTime',
          icon: '✅',
          color: const Color(0xFFEEF4FF),
        ),
      ],
    );
  }
}

class _BigStatCard extends StatelessWidget {
  const _BigStatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final String icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEAE5DF)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: Color(0xFF2E2A24),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: Color(0xFF8A8177),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RankedHabitRow extends StatelessWidget {
  const _RankedHabitRow({
    required this.habit,
    required this.streak,
    required this.onTap,
  });

  final Habit habit;
  final dynamic streak; // StreakResult
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rate = streak.completionRate as double;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEAE5DF)),
        ),
        child: Row(
          children: [
            Text(habit.icon ?? '✅', style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    habit.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: Color(0xFF2E2A24),
                    ),
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: rate,
                      minHeight: 4,
                      backgroundColor: const Color(0xFFEAE5DF),
                      valueColor:
                          const AlwaysStoppedAnimation(Color(0xFF7BAE8E)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '🔥 ${streak.currentStreak}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Color(0xFFD97B45),
                  ),
                ),
                Text(
                  '${(rate * 100).toInt()}%',
                  style: const TextStyle(
                      fontSize: 11, color: Color(0xFF8A8177)),
                ),
              ],
            ),
          ],
        ),
      ),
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

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.only(top: 40),
        child: Text(
          'No data yet — start logging habits!',
          style: TextStyle(color: Color(0xFF8A8177)),
        ),
      ),
    );
  }
}

class _BackupButton extends StatelessWidget {
  const _BackupButton();

  void _showBackupSheet(BuildContext context) {
    final repo = context.read<HabitRepository>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Color(0xFFF7F4EF),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.backup_outlined, color: Color(0xFF7BAE8E), size: 24),
                SizedBox(width: 10),
                Text(
                  'Data Export & Import',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF2E2A24)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Backup all your habits and logs offline, or restore from a previous JSON backup.',
              style: TextStyle(fontSize: 13, color: Color(0xFF8A8177)),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.file_download_outlined, size: 18),
                    label: const Text('Export JSON'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7BAE8E),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      final json = await repo.exportDataJson();
                      await Clipboard.setData(ClipboardData(text: json));
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Backup JSON copied to clipboard!')),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.file_upload_outlined, size: 18),
                    label: const Text('Import JSON'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF2E2A24),
                      side: const BorderSide(color: Color(0xFFD0C8BF)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showImportDialog(context, repo);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _showImportDialog(BuildContext context, HabitRepository repo) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Backup'),
        content: TextField(
          controller: controller,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: 'Paste backup JSON here...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7BAE8E), foregroundColor: Colors.white),
            onPressed: () async {
              try {
                final count = await repo.importDataJson(controller.text.trim());
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  context.read<AnalyticsLogic>().load();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Successfully imported $count habits!')),
                  );
                }
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text('Import failed: invalid JSON format ($e)')),
                  );
                }
              }
            },
            child: const Text('Restore'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.backup_outlined, color: Color(0xFF8A8177)),
      tooltip: 'Backup / Restore',
      onPressed: () => _showBackupSheet(context),
    );
  }
}


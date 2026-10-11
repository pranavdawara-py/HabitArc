import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'Analytics/Analytics.dart';
import 'Analytics/AnalyticsLogic.dart';
import 'Calendar/Calendar.dart';
import 'Calendar/CalendarLogic.dart';
import 'Habits/Habits.dart';
import 'Habits/HabitsLogic.dart';
import 'HabitForm/HabitForm.dart';
import 'Today/Today.dart';
import 'Today/TodayLogic.dart';
import 'core/notifications/notification_service.dart';
import 'data/habit_repository.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.initialize();
  runApp(const HabitArcApp());
}

// Root widget. Creates one HabitRepository instance shared across all screens
// and injects all screen-level providers via MultiProvider.
class HabitArcApp extends StatelessWidget {
  const HabitArcApp({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = HabitRepository();

    return MultiProvider(
      providers: [
        // Expose repo itself so screens that navigate can pass it down.
        Provider<HabitRepository>.value(value: repo),
        ChangeNotifierProvider(create: (_) => TodayLogic(repository: repo)),
        ChangeNotifierProvider(create: (_) => CalendarLogic(repository: repo)),
        ChangeNotifierProvider(create: (_) => HabitsLogic(repository: repo)),
        ChangeNotifierProvider(
            create: (_) => AnalyticsLogic(repository: repo)),
      ],
      child: MaterialApp(
        title: 'HabitArc',
        debugShowCheckedModeBanner: false,
        theme: _buildTheme(),
        home: const _Shell(),
      ),
    );
  }

  ThemeData _buildTheme() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF7BAE8E),
        surface: const Color(0xFFF7F4EF),
      ),
      scaffoldBackgroundColor: const Color(0xFFF7F4EF),
      textTheme: GoogleFonts.interTextTheme(),
    );
  }
}

// Bottom navigation shell — manages tab index and FAB.
class _Shell extends StatefulWidget {
  const _Shell();

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<HabitRepository>();

    const tabs = [
      Today(),
      CalendarScreen(),
      Habits(),
      Analytics(),
    ];

    // FAB is only shown on the Daily (0) and Habits (2) tabs.
    final showFab = _tabIndex == 0 || _tabIndex == 2;

    return Scaffold(
      body: IndexedStack(index: _tabIndex, children: tabs),
      floatingActionButton: showFab
          ? FloatingActionButton(
              heroTag: 'fab_add_habit',
              backgroundColor: const Color(0xFF7BAE8E),
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              onPressed: () => _openAddHabit(context, repo),
              child: const Icon(Icons.add),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: const Color(0xFFD9EDE2),
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Daily',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist),
            label: 'Habits',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Progress',
          ),
        ],
      ),
    );
  }

  Future<void> _openAddHabit(BuildContext context, HabitRepository repo) async {
    final changed = await showHabitForm(context, repo);
    if (changed && context.mounted) {
      context.read<TodayLogic>().silentRefresh();
      context.read<CalendarLogic>().silentRefresh();
      context.read<HabitsLogic>().silentRefresh();
      context.read<AnalyticsLogic>().silentRefresh();
    }
  }
}

import 'package:flutter/material.dart';

void main() {
  runApp(const HabitArcApp());
}

// Root widget. Owns the MaterialApp and global theme.
// Providers will be added here once screens are built.
class HabitArcApp extends StatelessWidget {
  const HabitArcApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HabitArc',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5C6BC0)),
        useMaterial3: true,
      ),
      home: const _Placeholder(),
    );
  }
}

// Temporary placeholder until the Dashboard screen is built.
class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text('HabitArc — coming soon'),
      ),
    );
  }
}

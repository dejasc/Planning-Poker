import 'package:flutter/material.dart';
import 'package:planning_poker_app/home_screen.dart';

void main() {
  runApp(const PlanningPokerApp());
}

class PlanningPokerApp extends StatelessWidget {
  const PlanningPokerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Planning Poker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF116D6E)),
        useMaterial3: true,
      ),
      home: const PlanningPokerHome(),
    );
  }
}

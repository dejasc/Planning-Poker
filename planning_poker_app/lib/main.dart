import 'dart:async';

import 'package:flutter/material.dart';
import 'package:planning_poker_app/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const PlanningPokerApp());
}

class PlanningPokerApp extends StatefulWidget {
  const PlanningPokerApp({super.key});

  @override
  State<PlanningPokerApp> createState() => _PlanningPokerAppState();
}

class _PlanningPokerAppState extends State<PlanningPokerApp> {
  static const String _darkModePreference = 'dark_mode_enabled';

  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSettings());
  }

  Future<void> _loadSettings() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    if (!mounted) {
      return;
    }
    setState(() {
      _isDarkMode = preferences.getBool(_darkModePreference) ?? false;
    });
  }

  void _setDarkMode(bool value) {
    setState(() => _isDarkMode = value);
    unawaited(_saveDarkMode(value));
  }

  Future<void> _saveDarkMode(bool value) async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_darkModePreference, value);
  }

  @override
  Widget build(BuildContext context) {
    final Color seedColor = const Color(0xFF116D6E);
    return MaterialApp(
      title: 'Planning Poker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seedColor),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: PlanningPokerHome(
        isDarkMode: _isDarkMode,
        onDarkModeChanged: _setDarkMode,
      ),
    );
  }
}

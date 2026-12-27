import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/game_api.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const GridClashApp());
}

class GridClashApp extends StatefulWidget {
  const GridClashApp({super.key});

  @override
  State<GridClashApp> createState() => _GridClashAppState();
}

class _GridClashAppState extends State<GridClashApp> {
  final GameApi _api = GameApi();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GridClash — Multiplayer Board Games',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: HomeScreen(api: _api),
    );
  }
}

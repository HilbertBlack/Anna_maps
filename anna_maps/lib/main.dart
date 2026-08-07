import 'package:flutter/material.dart';
import 'screens/campus_map_screen.dart';

void main() async {
  // Ensures Flutter engine bindings are initialized before accessing SQLite
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Anna Maps',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueAccent),
        useMaterial3: true,
      ),
      home: const CampusMapScreen(),
    );
  }
}
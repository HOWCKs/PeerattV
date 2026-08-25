import 'package:flutter/material.dart';

void main() {
  runApp(const PeerattVApp());
}

class PeerattVApp extends StatelessWidget {
  const PeerattVApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PeerattV',
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      home: const Scaffold(
        body: Center(
          child: Text('PeerattV - Inicializando...'),
        ),
      ),
    );
  }
}

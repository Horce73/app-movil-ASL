import 'package:flutter/material.dart';

import '../../../alphabet/presentation/screens/alphabet_learning_screen.dart';
import '../../../basic_gestures/presentation/screens/basic_gestures_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentIndex = 0;

  static const List<Widget> _pages = [
    AlphabetLearningScreen(),
    BasicGesturesScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.abc), label: 'Abecedario'),
          NavigationDestination(
            icon: Icon(Icons.waving_hand),
            label: 'Gestos basicos',
          ),
        ],
      ),
    );
  }
}

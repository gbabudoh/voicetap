import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:voicetap/screens/taps_screen.dart';
import 'package:voicetap/screens/send_screen.dart';
import 'package:voicetap/screens/settings_screen.dart';
import 'package:voicetap/screens/channel_screen.dart';
import 'package:voicetap/screens/vta_screen.dart';
import 'package:voicetap/utils/theme.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const SendScreen(),
    const TapsScreen(),
    const ChannelScreen(),
    const SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'vta_fab',
        onPressed: () {
          HapticFeedback.mediumImpact();
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const VTAScreen()),
          );
        },
        backgroundColor: AppTheme.primary,
        child: const Icon(Icons.assistant, color: Colors.white),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: AppTheme.primary.withOpacity(0.1), width: 1),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.mic_none_rounded),
              activeIcon: Icon(Icons.mic_rounded),
              label: 'SEND',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.graphic_eq_outlined),
              activeIcon: Icon(Icons.graphic_eq_rounded),
              label: 'TAPS',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.podcasts_outlined),
              activeIcon: Icon(Icons.podcasts),
              label: 'CHANNELS',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded),
              label: 'ACCOUNT',
            ),
          ],
        ),
      ),
    );
  }
}

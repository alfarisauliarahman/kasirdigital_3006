import 'package:flutter/material.dart';

import '../widgets/pos_bottom_nav.dart';
import 'history_screen.dart';
import 'kasir_screen.dart';
import 'katalog_screen.dart';
import 'settings_screen.dart';

/// Four-tab application shell scoped to an authenticated Firebase session.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  void _switchTab(int index) {
    if (_currentIndex == index) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          KasirScreen(onOpenCatalog: () => _switchTab(1)),
          KatalogScreen(onOpenKasir: () => _switchTab(0)),
          const HistoryScreen(),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: PosBottomNav(
        currentIndex: _currentIndex,
        onChanged: _switchTab,
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'dashboard_screen.dart';
import 'practice_hub_screen.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';
import 'subjects_screen.dart';

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  static const _titles = ['', 'Subjects', 'Practice', 'Progress'];

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(onSelectTab: (i) => setState(() => _index = i)),
      const SubjectsScreen(),
      const PracticeHubScreen(),
      const ProgressScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: _index == 0
            ? Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: const LinearGradient(
                        colors: [AppColors.english, AppColors.mathsLit],
                      ),
                    ),
                    child: const Icon(Icons.school, size: 16, color: Colors.white),
                  ),
                  const SizedBox(width: 9),
                  const Text('Matric Mock',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ],
              )
            : Text(_titles[_index]),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.tune, size: 22),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Subjects',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center),
            label: 'Practice',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Progress',
          ),
        ],
      ),
    );
  }
}

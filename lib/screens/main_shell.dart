import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/app_colors.dart';
import '../data/controllers/ai_controller.dart';
import '../data/controllers/news_controller.dart';
import '../data/controllers/task_controller.dart';
import '../data/controllers/tracker_controller.dart';
import 'home/home_screen.dart';
import 'habits/habits_screen.dart';
import 'journal/journal_screen.dart';
import 'notes/notes_screen.dart';
import 'more/more_screen.dart';
import 'shared/ai_bottom_sheet.dart';

import '../core/controller_registry.dart';

class MainShell extends StatefulWidget {
  final int initialIndex;
  const MainShell({super.key, this.initialIndex = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  late int _currentIndex;
  DateTime _lastActiveDay = DateTime.now();

  static const _pageContexts = ['Home', 'Habits', 'Journal', 'Notes', 'More'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    registerAllControllers();
    _currentIndex = widget.initialIndex;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final now = DateTime.now();
    final crossedMidnight = now.year != _lastActiveDay.year ||
        now.month != _lastActiveDay.month ||
        now.day != _lastActiveDay.day;
    _lastActiveDay = now;

    if (crossedMidnight) {
      if (Get.isRegistered<TaskController>()) {
        Get.find<TaskController>().refreshTodayLogs();
      }
      if (Get.isRegistered<TrackerController>()) {
        Get.find<TrackerController>().refreshDueRevisions();
      }
    }
    if (Get.isRegistered<NewsController>()) {
      Get.find<NewsController>().refresh();
    }
  }

  final List<Widget> _screens = const [
    HomeScreen(),
    HabitsScreen(),
    JournalScreen(),
    NotesScreen(),
    MoreScreen(),
  ];

  void _openAiSheet() {
    final aiCtrl = Get.find<AiController>();
    aiCtrl.setContext(_pageContexts[_currentIndex]);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AiBottomSheet(
        pageContext: _pageContexts[_currentIndex],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: Colors.white10, width: 0.5),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          backgroundColor: const Color.fromRGBO(20, 18, 80, 1),
          selectedItemColor: AppColors.primaryPurple,
          unselectedItemColor: Colors.white54,
          type: BottomNavigationBarType.fixed,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          elevation: 12,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.grid_view_rounded, size: 22),
              activeIcon: Icon(Icons.grid_view_rounded, size: 22),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.checklist_rtl_rounded, size: 22),
              activeIcon: Icon(Icons.checklist_rtl_rounded, size: 22),
              label: 'Habits',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.book_outlined, size: 22),
              activeIcon: Icon(Icons.book_rounded, size: 22),
              label: 'Journal',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.folder_copy_outlined, size: 22),
              activeIcon: Icon(Icons.folder_copy_rounded, size: 22),
              label: 'Notes',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.menu_rounded, size: 22),
              activeIcon: Icon(Icons.menu_rounded, size: 22),
              label: 'More',
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'ai_fab',
        onPressed: _openAiSheet,
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        elevation: 8,
        child: const Text(
          'AI',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}

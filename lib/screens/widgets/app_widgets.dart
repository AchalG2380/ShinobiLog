import 'package:flutter/material.dart';
import '../home/home_screen.dart';
import '../tasks/tasks_screen.dart';
import 'package:get/get.dart';
import '../stats/stats_screen.dart';

class CustomScreenHeader extends StatelessWidget {
  final String title;
  const CustomScreenHeader({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          IconButton(onPressed: () {}, icon: const Icon(Icons.arrow_back_ios)),
          Spacer(),
          Text(title),
          Spacer(),
          IconButton(onPressed: () {}, icon: const Icon(Icons.settings)),
        ],
      ),
    );
  }
}

class BottomBar extends StatelessWidget {
  const BottomBar({super.key});

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      color: Color.fromRGBO(58, 18, 144, 1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            onPressed: () => Get.to(() => const HomeScreen()),
            icon: const Icon(Icons.home, color: Colors.white, size: 30),
          ),
          IconButton(
            onPressed: () => Get.to(() => const TasksScreen()),
            icon: const Icon(Icons.task, color: Colors.white, size: 30),
          ),
          IconButton(
            onPressed: () => Get.to(() => const StatsScreen()),
            icon: const Icon(Icons.analytics, color: Colors.white, size: 30),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.person, color: Colors.white, size: 30),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../widgets/app_widgets.dart';
import '../widgets/task_widgets.dart';

final List<Widget> tasks = [
  OnTapTask(title: "Run"),
  OnTapTask(title: "Push-ups"),
];

final List<(String, String, bool)> dailyTask = [
  ("Run", "", true),
  ("Push-ups", "rewt", false),
];

final List<(String, String, bool)> weeklyTask = [
  ("Run", "wevtf", true),
  ("Push-ups", "", true),
];

final List<(String, String, bool)> monthlyTask = [
  ("Run", "", true),
  ("Push-ups", "trewb", false),
];

final List<(String, String, bool)> importantTask = [
  ("Run", "rwevfdas", false),
  ("Push-ups", "", true),
];

final List<(String, String, bool)> todoTask = [
  ("Run", "", true),
  ("Push-ups", "", true),
];

class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color.fromRGBO(10, 9, 67, 1),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomScreenHeader(title: "Tasks"),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () {},
                  child: Text(
                    "Tasks",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {},
                  icon: Icon(Icons.add, color: Colors.white, size: 20),
                ),
              ],
            ),
            Container(
              constraints: BoxConstraints(maxHeight: 230),
              width: double.infinity,
              margin: EdgeInsets.all(10),
              padding: EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Color.fromRGBO(37, 32, 91, 1),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(14),
                  topRight: Radius.circular(14),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: tasks),
              ),
            ),
            SizedBox(height: 14),

            Column(
              children: [
                TasksWidgets(
                  title: "Daily",
                  titles: dailyTask.map((task) => task.$1).toList(),
                  des: dailyTask.map((task) => task.$2).toList(),
                  done: dailyTask.map((task) => task.$3).toList(),
                ),
                TasksWidgets(
                  title: "Weekly",
                  titles: weeklyTask.map((task) => task.$1).toList(),
                  des: weeklyTask.map((task) => task.$2).toList(),
                  done: weeklyTask.map((task) => task.$3).toList(),
                ),
                TasksWidgets(
                  title: "Monthly",
                  titles: monthlyTask.map((task) => task.$1).toList(),
                  des: monthlyTask.map((task) => task.$2).toList(),
                  done: monthlyTask.map((task) => task.$3).toList(),
                ),
                TasksWidgets(
                  title: "Important",
                  titles: importantTask.map((task) => task.$1).toList(),
                  des: importantTask.map((task) => task.$2).toList(),
                  done: importantTask.map((task) => task.$3).toList(),
                ),
                TasksWidgets(
                  title: "Monthly",
                  titles: monthlyTask.map((task) => task.$1).toList(),
                  des: monthlyTask.map((task) => task.$2).toList(),
                  done: monthlyTask.map((task) => task.$3).toList(),
                ),
              ],
            ),

            Column(
              children: [
                Text("Today"),
                Row(children: []),
                Text("Daily"),
                Row(children: []),
                Text("Weekly"),
                Row(children: []),
                Text("Monthly"),
                Row(children: []),
              ],
            ),
            Column(
              children: [
                Text("Important"),
                Row(children: []),
                Text("To-DO"),
                Row(children: []),
              ],
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: ElevatedButton(
                onPressed: () {},
                child: Icon(Icons.add_circle),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomBar(),
    );
  }
}

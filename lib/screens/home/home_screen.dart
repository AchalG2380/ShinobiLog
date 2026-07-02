import 'package:flutter/material.dart';
import '../widgets/app_widgets.dart';
import '../widgets/task_widgets.dart';

final List<Row> tasks = [
  Row(
    children: [
      OnTapTask(title: "Run"),
      OnTapTask(title: "Push-ups"),
    ],
  ),
];
final List<Widget> notes = [
  Notes(title: "Bike", note: "N160"),
  Notes(title: "GDG", note: "1 lack"),
];
final List<Widget> importantTasks = [
  ImportantTasks(title: "Bike", des: "N160"),
  ImportantTasks(title: "GDG", des: "1 lack"),
];

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color.fromRGBO(10, 9, 67, 1),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomScreenHeader(title: "Home"),

            HomeWidgets(title: "Tasks", widgets: tasks),
            HomeWidgets(title: "Notes", widgets: notes),
            HomeWidgets(title: "Important Tasks", widgets: importantTasks),

            Text(
              "Chart",
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomBar(),
    );
  }
}

class HomeWidgets extends StatelessWidget {
  final String title;
  final List<Widget> widgets;
  const HomeWidgets({super.key, required this.title, required this.widgets});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Container(
          constraints: BoxConstraints(maxHeight: 230),
          margin: EdgeInsets.all(10),
          padding: EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Color.fromRGBO(37, 32, 91, 1),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(14),
              topRight: Radius.circular(14),
            ),
          ),
          child: SingleChildScrollView(child: Column(children: widgets)),
        ),
      ],
    );
  }
}

//             Text(
//               "Tasks",
//               style: TextStyle(
//                 fontSize: 20,
//                 fontWeight: FontWeight.bold,
//                 color: Colors.white,
//               ),
//             ),
//             Row(
//               children: [
//                 OnTapTask(title: "Run"),
//                 OnTapTask(title: "Push-ups"),
//               ],
//             ),
//             SizedBox(height: 14),
//             Text(
//               "Notes",
//               style: TextStyle(
//                 fontSize: 20,
//                 fontWeight: FontWeight.bold,
//                 color: Colors.white,
//               ),
//             ),
//             Container(
//               constraints: BoxConstraints(maxHeight: 230),
//               padding: EdgeInsets.all(14),
//               decoration: BoxDecoration(
//                 color: Color.fromRGBO(37, 32, 91, 1),
//                 borderRadius: BorderRadius.only(
//                   topLeft: Radius.circular(14),
//                   topRight: Radius.circular(14),
//                 ),
//               ),
//               child: SingleChildScrollView(
//                 child: Column(
//                   children: [
//                     Notes(title: "Bike", note: "N160"),
//                     Notes(title: "GDG", note: "1 lack"),
//                   ],
//                 ),
//               ),
//             ),
//             SizedBox(height: 14),
//             Text(
//               "Important Tasks",
//               style: TextStyle(
//                 color: Colors.white,
//                 fontWeight: FontWeight.bold,
//                 fontSize: 20,
//               ),
//             ),
//             Container(
//               constraints: BoxConstraints(maxHeight: 230),
//               padding: EdgeInsets.all(14),
//               decoration: BoxDecoration(
//                 color: Color.fromRGBO(53, 48, 117, 1),
//                 borderRadius: BorderRadius.only(
//                   topLeft: Radius.circular(14),
//                   topRight: Radius.circular(14),
//                 ),
//               ),
//               child: SingleChildScrollView(
//                 child: Column(
//                   children: [
//                     ImportantTasks(title: "Bike", des: "N160"),
//                     ImportantTasks(title: "GDG", des: "1 lack"),
//                   ],
//                 ),
//               ),
//             ),
//             SizedBox(height: 14),

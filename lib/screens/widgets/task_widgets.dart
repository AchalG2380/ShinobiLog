import 'package:flutter/material.dart';

class OnTapTask extends StatelessWidget {
  final String title;
  final Widget? icon;

  const OnTapTask({required this.title, this.icon, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.all(5),
      padding: EdgeInsets.all(5),
      height: 80,
      width: 80,
      decoration: BoxDecoration(
        color: Color.fromRGBO(93, 19, 153, 1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color.fromRGBO(162, 35, 217, 1)),
      ),
      child: Column(
        children: [
          icon != null
              ? icon!
              : const Icon(Icons.star, color: Colors.white, size: 25),
          SizedBox(height: 9),
          Text(title, style: TextStyle(color: Colors.white, fontSize: 14)),
        ],
      ),
    );
  }
}

class Notes extends StatelessWidget {
  final String title;
  final String note;

  const Notes({required this.title, required this.note, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(9),
      margin: EdgeInsets.all(5),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Color.fromRGBO(93, 19, 153, 1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color.fromRGBO(162, 35, 217, 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: Colors.white, fontSize: 20)),
          Text(
            note,
            style: TextStyle(
              color: const Color.fromARGB(255, 192, 192, 192),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class ImportantTasks extends StatelessWidget {
  final String title;
  final String des;

  const ImportantTasks({super.key, required this.title, required this.des});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(9),
      margin: EdgeInsets.all(5),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Color.fromRGBO(81, 22, 148, 1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color.fromRGBO(134, 34, 199, 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: Colors.white, fontSize: 20)),
          Text(
            des,
            style: TextStyle(
              color: const Color.fromARGB(255, 192, 192, 192),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class TasksWidgets extends StatelessWidget {
  final String title;
  final List<String> titles;
  final List<String> des;
  final List<bool> done;
  const TasksWidgets({
    super.key,
    required this.title,
    required this.titles,
    required this.des,
    required this.done,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 10.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Container(
            constraints: BoxConstraints(maxHeight: 230),
            padding: EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Color.fromRGBO(37, 32, 91, 1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Color.fromRGBO(156, 93, 227, 1)),
            ),
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < titles.length; i++) ...[
                    Row(
                      children: [
                        Checkbox(onChanged: (bool? value) {}, value: done[i]),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                titles[i],
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                des[i],
                                style: TextStyle(
                                  color: Color.fromARGB(255, 187, 187, 187),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (i < titles.length - 1)
                      Divider(color: Colors.white24, thickness: 1, height: 16),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

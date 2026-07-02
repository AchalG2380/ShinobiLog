import 'package:flutter/material.dart';
import '../widgets/app_widgets.dart';
import 'widgets/stats_widgets.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color.fromRGBO(10, 9, 67, 1),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(14),
        child: Column(
          children: [
            CustomScreenHeader(title: "Performance"),
            Row(
              children: [
                StatsCard(title: "Completion", value: "29%"),
                StatsCard(title: "Tasks Done", value: "4"),
                StatsCard(title: "Day Streak", value: "7"),
              ],
            ),
            SizedBox(height: 14),

            //Chart Widgets
          ],
        ),
      ),
      bottomNavigationBar: BottomBar(),
    );
  }
}

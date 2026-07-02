import 'package:flutter/material.dart';
import '../widgets/app_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [CustomScreenHeader(title: "Profile")]),
      ),
      bottomNavigationBar: BottomBar(),
    );
  }
}

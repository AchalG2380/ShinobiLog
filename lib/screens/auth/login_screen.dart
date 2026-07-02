import 'package:flutter/material.dart';
import '../auth/signup_screen.dart';
import 'package:get/get.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color.fromRGBO(10, 9, 67, 1),
      body: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black,
              offset: Offset(0, 0),
              blurRadius: 10,
            ),
          ],
        ),
        child: Column(
          children: [
            Text("Login"),
            TextField(decoration: InputDecoration(labelText: "Username")),
            TextField(decoration: InputDecoration(labelText: "Password")),
            ElevatedButton(onPressed: () {}, child: Text("Login")),
            TextButton(
              onPressed: () => Get.to(() => const SignupScreen()),
              child: Text("Don't have an account? Sign Up"),
            ),
          ],
        ),
      ),
    );
  }
}

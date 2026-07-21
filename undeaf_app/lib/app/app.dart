import 'package:flutter/material.dart';
import 'package:undeaf/features/auth/services/auth_service.dart';
import 'package:undeaf/features/auth/pages/landing_page.dart';
import 'package:undeaf/features/home/pages/home_page.dart';

class UndeafApp extends StatelessWidget {
  const UndeafApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Undeaf',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFe5f2fd)),
        useMaterial3: true,
      ),
      debugShowCheckedModeBanner: false,
      home: FutureBuilder<bool>(
        future: AuthService().isLoggedIn(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          } else if (snapshot.data == true) {
            return const HomePage();
          } else {
            return const LandingPage();
          }
        },
      ),
    );
  }
}

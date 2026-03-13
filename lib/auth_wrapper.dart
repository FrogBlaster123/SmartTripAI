import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_trip/home_screen.dart';
import 'package:smart_trip/login_screen.dart';
import 'package:smart_trip/profile_provider.dart'; // 1. Import

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData) {
          // --- THIS IS THE FIX ---
          // User is logged in.
          // We wrap the HomeScreen in the ProfileProvider
          // so that HomeScreen AND any screen it navigates to (like ProfileScreen)
          // can access it.
          return ChangeNotifierProvider(
            create: (_) => ProfileProvider(snapshot.data!.uid),
            child: const HomeScreen(),
          );
          // --- END FIX ---

        } else {
          // User is logged out
          return const LoginScreen();
        }
      },
    );
  }
}


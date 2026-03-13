import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart'; // Import provider
import 'package:smart_trip/auth_wrapper.dart';
import 'package:smart_trip/firebase_options.dart';
import 'package:smart_trip/theme_provider.dart'; // Import our new notifier

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Enable offline persistence
  FirebaseFirestore.instance.settings =
  const Settings(persistenceEnabled: true);

  // 1. Wrap our entire app in the ThemeNotifier
  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeNotifier(),
      child: const SmartTripApp(),
    ),
  );
}

class SmartTripApp extends StatelessWidget {
  const SmartTripApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 2. Listen to the notifier
    final themeNotifier = Provider.of<ThemeNotifier>(context);

    return MaterialApp(
      title: 'SmartTrip AI',
      debugShowCheckedModeBanner: false,

      // 3. Set the light and dark themes
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blueAccent,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blueAccent,
          brightness: Brightness.dark,
        ),
      ),

      // 4. Use the value from the notifier to set the theme
      themeMode: themeNotifier.themeMode,

      home: const AuthWrapper(),
    );
  }
}


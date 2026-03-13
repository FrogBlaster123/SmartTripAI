import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:smart_trip/preferences_screen.dart';
import 'package:smart_trip/theme_provider.dart';
import 'package:provider/provider.dart';
import 'package:smart_trip/profile_provider.dart';
import 'package:smart_trip/manage_profiles_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final themeNotifier = Provider.of<ThemeNotifier>(context);

    // --- FIX 1: Get the ProfileProvider and the active profile ---
    final profileProvider = Provider.of<ProfileProvider>(context);

    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        // Remove the default back button
        automaticallyImplyLeading: false,
      ),

      // --- FIX 2: Add SingleChildScrollView to prevent overflow ---
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // --- The Profile Card ---
              SizedBox(
                width: double.infinity,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  elevation: 8,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16.0)),
                  child: Column(
                    children: [
                      // The gradient banner
                      Container(
                        height: 120,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.blueAccent, Colors.blue.shade300],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                      ),

                      // The avatar
                      Transform.translate(
                        offset: const Offset(0, -50), // Overlap the banner
                        child: CircleAvatar(
                          radius: 50,
                          backgroundColor: Colors.white,
                          child: CircleAvatar(
                            radius: 46,
                            // Placeholder Icon
                            child: Icon(
                              Icons.person,
                              size: 60,
                              color: Colors.grey.shade400,
                            ),
                            backgroundColor: Colors.grey.shade200,
                          ),
                        ),
                      ),

                      // User Info
                      Padding(
                        padding:
                        const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                        child: Column(
                          children: [
                            Text(
                              // --- FIX 3: Use the profileProvider to get the name ---
                              profileProvider.activeProfile?.name ??
                                  'Loading...',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              user?.email ?? 'No email found',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // --- The Options List ---
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0)),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.people_outline),
                      title: const Text('Manage Profiles'),
                      subtitle: const Text('Add or switch traveler profiles'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        // --- THIS IS THE FIX ---
                        // We must pass the ProfileProvider to the ManageProfilesScreen
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ChangeNotifierProvider.value(
                              value: Provider.of<ProfileProvider>(context,
                                  listen: false),
                              child: const ManageProfilesScreen(),
                            ),
                          ),
                        );
                        // --- END FIX ---
                      },
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(isDarkMode
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined),
                      title: const Text('Dark Theme'),
                      subtitle:
                      const Text('Toggle between light and dark mode'),
                      trailing: Switch(
                        value: isDarkMode,
                        onChanged: (newValue) {
                          // This calls the function in our ThemeNotifier
                          themeNotifier.toggleTheme(newValue);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ), // --- FIX 4: Correctly close Column ---
        ), // --- FIX 5: Correctly close Padding ---
      ), // --- FIX 6: Correctly close SingleChildScrollView ---

      // --- START: ADDED BOTTOM NAVIGATION ---

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // Navigate to the PreferencesScreen to create a new trip
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ChangeNotifierProvider.value(
                value: Provider.of<ProfileProvider>(context, listen: false),
                child: const PreferencesScreen(),
              ),
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8.0,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              // Left side icon (Home button)
              IconButton(
                iconSize: 28.0,
                icon: const Icon(Icons.home_outlined), // Use outline icon
                onPressed: () {
                  // Pop this screen to go back to Home
                  Navigator.of(context).pop();
                },
              ),
              // Right side icon (Profile button)
              IconButton(
                iconSize: 28.0,
                // Use the filled icon since we are on this screen
                icon: const Icon(Icons.person),
                onPressed: () {
                  // Do nothing, we are already here
                },
              ),
            ],
          ),
        ),
      ),
      // --- END: ADDED BOTTOM NAVIGATION ---
    );
  }
}


import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_trip/profile_provider.dart';

class ManageProfilesScreen extends StatefulWidget {
  const ManageProfilesScreen({super.key});

  @override
  State<ManageProfilesScreen> createState() => _ManageProfilesScreenState();
}

class _ManageProfilesScreenState extends State<ManageProfilesScreen> {
  // This is used for the "Add New Profile" dialog
  final TextEditingController _profileNameController = TextEditingController();

  @override
  void dispose() {
    _profileNameController.dispose();
    super.dispose();
  }

  // --- THIS IS THE NEW DIALOG FUNCTION ---
  Future<void> _showAddProfileDialog() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Get the provider, but don't listen
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);

    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('New Profile'),
          content: TextField(
            controller: _profileNameController,
            autofocus: true,
            decoration: const InputDecoration(hintText: "e.g., 'Family Trip'"),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () {
                _profileNameController.clear();
                Navigator.of(dialogContext).pop();
              },
            ),
            FilledButton(
              child: const Text('Add'),
              onPressed: () {
                final String profileName = _profileNameController.text;
                if (profileName.isNotEmpty) {
                  // Call the provider function
                  profileProvider.addProfile(profileName, user.uid);
                  _profileNameController.clear();
                  Navigator.of(dialogContext).pop();
                }
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // We use Consumer to listen for changes in the provider
    return Consumer<ProfileProvider>(
      builder: (context, profileProvider, child) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Manage Profiles'),
          ),
          body: profileProvider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: profileProvider.profiles.length,
            itemBuilder: (context, index) {
              final profile = profileProvider.profiles[index];
              final bool isActive =
                  profile.id == profileProvider.activeProfile?.id;

              return Card(
                child: ListTile(
                  title: Text(
                    profile.name,
                    style: TextStyle(
                      fontWeight:
                      isActive ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  // Show a checkmark if this is the active profile
                  trailing: isActive
                      ? const Icon(Icons.check, color: Colors.blueAccent)
                      : null,
                  onTap: () {
                    // Tap to set this profile as active
                    profileProvider.setActiveProfile(profile);
                  },
                ),
              );
            },
          ),
          floatingActionButton: FloatingActionButton.extended(
            icon: const Icon(Icons.add),
            label: const Text('New Profile'),
            onPressed: _showAddProfileDialog,
          ),
        );
      },
    );
  }
}


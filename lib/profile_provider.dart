import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_trip/profile_model.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ProfileProvider extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  List<Profile> _profiles = [];
  Profile? _activeProfile;

  List<Profile> get profiles => _profiles;
  Profile? get activeProfile => _activeProfile;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  ProfileProvider(String userId) {
    loadProfiles(userId);
  }

  Future<void> loadProfiles(String userId) async {
    if (userId.isEmpty) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    _isLoading = true;
    notifyListeners();
    try {
      final snapshot =
      await _db.collection('users').doc(userId).collection('profiles').get();

      if (snapshot.docs.isEmpty) {
        // If no profiles, create a default one
        await addProfile("My First Profile", userId, isDefault: true);
      } else {
        _profiles = snapshot.docs
            .map((doc) => Profile.fromFirestore(doc))
            .toList();

        // Try to find the active profile, or just pick the first one
        final activeId = _profiles.firstWhere((p) => p.isActive, orElse: () => _profiles.first).id;
        _activeProfile = _profiles.firstWhere((p) => p.id == activeId);
      }
    } catch (e) {
      print("Error loading profiles: $e");
      // Handle error, maybe set an error state
    }
    _isLoading = false;
    notifyListeners();
  }

  // --- THIS IS THE NEWLY IMPLEMENTED FUNCTION ---
  Future<void> addProfile(String name, String userId, {bool isDefault = false}) async {
    if (userId.isEmpty) return;

    try {
      // 1. Create the new profile data
      final newProfileData = {
        'name': name,
        'createdAt': FieldValue.serverTimestamp(),
        'isActive': isDefault, // Make it active if it's the first one
      };

      // 2. Save to Firestore
      final docRef = await _db
          .collection('users')
          .doc(userId)
          .collection('profiles')
          .add(newProfileData);

      // 3. Create a local Profile object with the new ID
      final newProfile = Profile(
        id: docRef.id,
        name: name,
        isActive: isDefault,
      );

      // 4. Add to our local list and notify the app
      _profiles.add(newProfile);

      // If it's the first profile, set it as active
      if (isDefault) {
        _activeProfile = newProfile;
      }

      notifyListeners();

    } catch (e) {
      print("Error adding profile: $e");
    }
  }

  // --- THIS FUNCTION IS ALSO NEW ---
  void setActiveProfile(Profile profile) {
    // We'll just update this locally for now for a fast UI
    // A more robust app would save this preference to Firestore
    _activeProfile = profile;
    notifyListeners();
  }
}


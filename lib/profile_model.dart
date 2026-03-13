import 'package:cloud_firestore/cloud_firestore.dart';

class Profile {
  final String id;
  final String name;
  final bool isActive;

  // --- THIS IS THE FIX ---
  // We were missing this main constructor
  Profile({
    required this.id,
    required this.name,
    required this.isActive,
  });
  // --- END FIX ---

  factory Profile.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    // Now this line (and the line in profile_provider) will work
    return Profile(
      id: doc.id,
      name: data['name'] ?? 'Unnamed Profile',
      isActive: data['isActive'] ?? false,
    );
  }
}


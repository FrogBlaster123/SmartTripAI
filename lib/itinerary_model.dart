import 'package:cloud_firestore/cloud_firestore.dart';

class Itinerary {
  final String id;
  final String location;
  final double budget;
  final int durationDays;
  final List<String> interests;
  final DateTime startDate;
  final DateTime endDate;
  // --- NEW FIELD ---
  final int travelers;
  // --- END NEW FIELD ---

  Itinerary({
    required this.id,
    required this.location,
    required this.budget,
    required this.durationDays,
    required this.interests,
    required this.startDate,
    required this.endDate,
    // --- NEW FIELD ---
    required this.travelers,
    // --- END NEW FIELD ---
  });

  factory Itinerary.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    DateTime start = (data['startDate'] is Timestamp)
        ? (data['startDate'] as Timestamp).toDate()
        : (data['startDate'] ?? DateTime.now());

    DateTime end = (data['endDate'] is Timestamp)
        ? (data['endDate'] as Timestamp).toDate()
        : (data['endDate'] ?? DateTime.now());

    return Itinerary(
      id: doc.id,
      location: data['location'] ?? 'Unknown Location',
      budget: (data['budget'] ?? 0.0).toDouble(),
      durationDays: (data['durationDays'] ?? 1).toInt(),
      interests: List<String>.from(data['interests'] ?? []),
      startDate: start,
      endDate: end,
      // --- NEW FIELD ---
      // Default to 1 traveler if not specified
      travelers: (data['travelers'] ?? 1).toInt(),
      // --- END NEW FIELD ---
    );
  }
}
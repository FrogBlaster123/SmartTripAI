import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:smart_trip/itinerary_model.dart';
import 'package:smart_trip/api_keys.dart';
import 'package:provider/provider.dart';
import 'package:smart_trip/profile_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:collection/collection.dart';
import 'package:flutter/services.dart';

class ItineraryScreen extends StatefulWidget {
  final Itinerary itinerary;

  const ItineraryScreen({super.key, required this.itinerary});

  @override
  State<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends State<ItineraryScreen> {
  bool _isLoading = false;
  String _statusMessage = '';
  List<dynamic> _dailyPlans = [];
  final Map<String, LatLng> _activityCoordinates = {}; // Cache for coordinates

  GoogleMapController? _mapController;
  LatLng? _cityCenter;
  final Set<Marker> _markers = {};

  // --- BUDGET TRACKING STATE ---
  late Stream<QuerySnapshot> _expenseStream;
  double _totalEstimatedCost = 0.0;
  final TextEditingController _expenseDescController = TextEditingController();
  final TextEditingController _expenseAmountController = TextEditingController();
  // --- END BUDGET STATE ---

  @override
  void initState() {
    super.initState();
    _getCityCoordinates();
    _setupExpenseStream(); // Set up the expense stream
  }

  @override
  void dispose() {
    // Dispose all controllers
    _expenseDescController.dispose();
    _expenseAmountController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  // --- Setup Expense Stream ---
  void _setupExpenseStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final profileProvider =
    Provider.of<ProfileProvider>(context, listen: false);
    final activeProfile = profileProvider.activeProfile;
    if (activeProfile == null) return;

    _expenseStream = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('profiles')
        .doc(activeProfile.id)
        .collection('itineraries')
        .doc(widget.itinerary.id)
        .collection('expenses')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // --- Get City Coordinates ---
  Future<void> _getCityCoordinates() async {
    try {
      List<Location> locations =
      await locationFromAddress(widget.itinerary.location);
      if (locations.isNotEmpty) {
        setState(() {
          _cityCenter =
              LatLng(locations.first.latitude, locations.first.longitude);
          _markers.clear();
          _markers.add(
            Marker(
              markerId: MarkerId(widget.itinerary.location),
              position: _cityCenter!,
              infoWindow: InfoWindow(title: widget.itinerary.location),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueAzure),
            ),
          );
        });
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error getting city coordinates: $e');
      }
      setState(() {
        _cityCenter = const LatLng(35.6764, 139.6500); // Default to Tokyo
      });
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  // --- Get Weather Forecast ---
  Future<String> _getWeatherForecast() async {
    try {
      setState(() {
        _statusMessage = 'Fetching weather forecast...';
      });

      List<Location> locations =
      await locationFromAddress(widget.itinerary.location);
      if (locations.isEmpty) return 'No weather forecast found.';

      final location = locations.first;
      final url =
          'https://api.openweathermap.org/data/2.5/forecast/daily?lat=${location.latitude}&lon=${location.longitude}&cnt=${widget.itinerary.durationDays}&appid=$openWeatherApiKey&units=metric';

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final list = data['list'] as List;

        String forecastString =
            "Here is the ${widget.itinerary.durationDays}-day forecast:\n";
        for (int i = 0; i < list.length; i++) {
          final day = list[i];
          final date = DateTime.fromMillisecondsSinceEpoch(day['dt'] * 1000);
          final temp = day['temp']['day'];
          final description = day['weather'][0]['description'];
          forecastString +=
          "Day ${i + 1} (${date.month}/${date.day}): $description, $temp°C\n";
        }

        final conditions =
        list.map((day) => day['weather'][0]['main'] as String).toList();
        final commonCondition = conditions
            .groupListsBy((e) => e)
            .entries
            .reduce((a, b) => a.value.length > b.value.length ? a : b)
            .key;
        forecastString += "\nOverall weather condition: $commonCondition.";

        return forecastString;
      } else {
        return 'Weather forecast is unavailable.';
      }
    } catch (e) {
      if (kDebugMode) {
        print("Error fetching weather: $e");
      }
      return 'Weather forecast is unavailable.';
    }
  }

  // --- Generate AI Itinerary ---
  Future<void> _generateItinerary() async {
    setState(() {
      _isLoading = true;
      _dailyPlans = [];
      _totalEstimatedCost = 0.0;
      _activityCoordinates.clear();
      _markers.removeWhere(
              (m) => m.markerId.value != widget.itinerary.location);
    });

    try {
      final weatherData = await _getWeatherForecast();

      setState(() {
        _statusMessage = 'Generating AI itinerary...';
      });

      final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: geminiApiKey,
        generationConfig: GenerationConfig(
          responseMimeType: "application/json",
        ),
      );

      final interestsString = widget.itinerary.interests.join(', ');

      final prompt = """
      You are an expert travel planner. Generate a day-by-day itinerary for a trip to ${widget.itinerary.location}
      for ${widget.itinerary.durationDays} days with a total budget of \$${widget.itinerary.budget}.
      The traveler is interested in: $interestsString.

      $weatherData
      
      Use this weather data to plan the trip. For example, plan indoor activities like museums or shopping on rainy days.

      IMPORTANT: You MUST respond with ONLY a valid JSON object. Do not include any text before or after the JSON.
      The JSON object must follow this exact schema:

      {
        "itinerary": [
          {
            "day": 1,
            "title": "Example: Arrival and Local Exploration",
            "activities": [
              {
                "time_of_day": "Morning",
                "place_name": "Example: Tokyo Tower",
                "description": "A brief, one-sentence description.",
                "estimated_cost": 25
              },
              {
                "time_of_day": "Afternoon",
                "place_name": "Example: Meiji Shrine",
                "description": "Explore the famous shrine.",
                "estimated_cost": 0
              }
            ]
          }
        ]
      }
      
      Generate a plan for all ${widget.itinerary.durationDays} days. 
      Ensure 'place_name' is a real, searchable location.
      Ensure 'estimated_cost' is an integer representing the cost in \$.
      """;

      final response = await model.generateContent([Content.text(prompt)]);
      final responseText = response.text;

      if (responseText == null) {
        throw Exception('No response from AI.');
      }

      final Map<String, dynamic> parsedJson = jsonDecode(responseText);
      final List<dynamic> itineraryPlans = parsedJson['itinerary'] ?? [];

      double tempEstimatedCost = 0.0;
      for (var day in itineraryPlans) {
        for (var activity in (day['activities'] ?? [])) {
          tempEstimatedCost += (activity['estimated_cost'] ?? 0).toDouble();
        }
      }

      setState(() {
        _dailyPlans = itineraryPlans;
        _totalEstimatedCost = tempEstimatedCost;
        _isLoading = false;
        _statusMessage = '';
      });

      _updateMapMarkers();
    } catch (e) {
      if (kDebugMode) {
        print('Error generating itinerary: $e');
      }
      String errorMessage = 'Could not generate itinerary. $e';
      if (e is GenerativeAIException) {
        errorMessage =
        'The AI model is currently busy. Please try again in a moment.';
      }
      setState(() {
        _isLoading = false;
        _dailyPlans = [
          {'error': errorMessage}
        ];
        _statusMessage = '';
      });
    }
  }

  // --- Update Map Markers ---
  Future<void> _updateMapMarkers() async {
    final List<String> placeNames = [];
    for (var day in _dailyPlans) {
      for (var activity in (day['activities'] as List)) {
        placeNames.add(activity['place_name'] as String);
      }
    }

    final newMarkers = <Marker>{};
    for (var placeName in placeNames) {
      try {
        List<Location> locations = await locationFromAddress(
            "$placeName, ${widget.itinerary.location}");
        if (locations.isNotEmpty) {
          final location = locations.first;
          final latLng = LatLng(location.latitude, location.longitude);

          _activityCoordinates[placeName] = latLng;

          newMarkers.add(
            Marker(
              markerId: MarkerId(placeName),
              position: latLng,
              infoWindow: InfoWindow(title: placeName),
            ),
          );
        }
      } catch (e) {
        if (kDebugMode) {
          print("Error geocoding place $placeName: $e");
        }
      }
    }

    setState(() {
      _markers.addAll(newMarkers);
    });
  }

  // --- On Activity Tapped (Map Animation) ---
  void _onActivityTapped(String placeName) {
    final latLng = _activityCoordinates[placeName];
    if (latLng != null && _mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(latLng, 15.0),
      );
    }
  }

  // --- Share as Text ---
  Future<void> _shareItinerary() async {
    if (_dailyPlans.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Generate an itinerary first!')),
      );
      return;
    }

    String shareText = 'My Trip to ${widget.itinerary.location}\n\n';
    for (var dayPlan in _dailyPlans) {
      shareText += 'Day ${dayPlan['day']}: ${dayPlan['title']}\n';
      for (var activity in (dayPlan['activities'] as List)) {
        shareText +=
        '  • ${activity['place_name']} (${activity['time_of_day']}): ${activity['description']}\n';
      }
      shareText += '\n';
    }

    await Share.share(shareText, subject: 'My Trip Itinerary');
  }

  // --- Show Add/Edit Expense Dialog ---
  Future<void> _showAddExpenseDialog(
      {String? docId, String? currentDesc, double? currentAmount}) async {
    final bool isEditing = docId != null;
    _expenseDescController.text = currentDesc ?? '';
    _expenseAmountController.text = currentAmount?.toStringAsFixed(0) ?? '';

    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(isEditing ? 'Edit Expense' : 'Add New Expense'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _expenseDescController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: "e.g., 'Lunch at Tokyo Tower'",
                ),
              ),
              TextField(
                controller: _expenseAmountController,
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  prefixText: '\$',
                ),
                keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                ],
              ),
            ],
          ),
          actions: <Widget>[
            if (isEditing)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Delete'),
                onPressed: () {
                  _deleteExpense(docId!);
                  Navigator.of(dialogContext).pop();
                },
              ),
            const Spacer(),
            TextButton(
              child: const Text('Cancel'),
              onPressed: () {
                _expenseDescController.clear();
                _expenseAmountController.clear();
                Navigator.of(dialogContext).pop();
              },
            ),
            FilledButton(
              child: Text(isEditing ? 'Update' : 'Add'),
              onPressed: () {
                final String description = _expenseDescController.text;
                final double? amount =
                double.tryParse(_expenseAmountController.text);

                if (description.isNotEmpty && amount != null && amount > 0) {
                  if (isEditing) {
                    _updateExpense(docId, description, amount);
                  } else {
                    _addExpense(amount, description);
                  }
                  _expenseDescController.clear();
                  _expenseAmountController.clear();
                  Navigator.of(dialogContext).pop();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content:
                        Text('Please enter a valid description and amount.')),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }

  // --- Firestore Expense Logic ---
  DocumentReference _getItineraryDocRef() {
    final user = FirebaseAuth.instance.currentUser!;
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('profiles')
        .doc(profileProvider.activeProfile!.id)
        .collection('itineraries')
        .doc(widget.itinerary.id);
  }

  Future<void> _addExpense(double amount, String description) async {
    try {
      await _getItineraryDocRef().collection('expenses').add({
        'description': description,
        'amount': amount,
        'createdAt': FieldValue.serverTimestamp(),
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Expense added!'), backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add expense: $e')),
      );
    }
  }

  Future<void> _updateExpense(
      String? docId, String description, double amount) async {
    if (docId == null) return;
    try {
      await _getItineraryDocRef().collection('expenses').doc(docId).update({
        'description': description,
        'amount': amount,
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Expense updated!'), backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update expense: $e')),
      );
    }
  }

  Future<void> _deleteExpense(String docId) async {
    try {
      await _getItineraryDocRef().collection('expenses').doc(docId).delete();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Expense deleted!'), backgroundColor: Colors.red),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete expense: $e')),
      );
    }
  }

  // --- MAIN BUILD METHOD ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.itinerary.location),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: _shareItinerary,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- MAP ---
            Hero(
              tag: widget.itinerary.id,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12.0),
                child: SizedBox(
                  height: 300,
                  child: _cityCenter == null
                      ? const Center(child: CircularProgressIndicator())
                      : GoogleMap(
                    onMapCreated: _onMapCreated,
                    initialCameraPosition: CameraPosition(
                      target: _cityCenter!,
                      zoom: 12.0,
                    ),
                    markers: _markers,
                    compassEnabled: false,
                    mapToolbarEnabled: false,
                    zoomControlsEnabled: false,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // --- TRIP DETAILS & BUDGET TRACKER CARD ---
            SizedBox(
              width: double.infinity,
              child: Card(
                clipBehavior: Clip.antiAlias,
                elevation: 4,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding:
                      const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0),
                      child: Text(
                        'Trip Details',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),

                    // --- Live Budget Tracker ---
                    StreamBuilder<QuerySnapshot>(
                      stream: _expenseStream,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return const ListTile(
                              title: Text('Error loading expenses.'));
                        }

                        double totalSpent = 0.0;
                        List<QueryDocumentSnapshot> expenseDocs = [];

                        if (snapshot.hasData) {
                          expenseDocs = snapshot.data!.docs;
                          for (var doc in expenseDocs) {
                            totalSpent += (doc['amount'] as num).toDouble();
                          }
                        }

                        double budget = widget.itinerary.budget;
                        double progress = (budget == 0 || totalSpent == 0)
                            ? 0.0
                            : (totalSpent / budget);
                        if (progress > 1.0) progress = 1.0;

                        return Column(
                          children: [
                            ListTile(
                              leading: Icon(
                                Icons.wallet_outlined,
                                color: progress > 0.9
                                    ? Colors.red
                                    : Colors.green,
                              ),
                              title: const Text('Budget Tracker'),
                              subtitle: Column(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  LinearProgressIndicator(
                                    value: progress,
                                    backgroundColor: Colors.grey.shade300,
                                    color: progress > 0.9
                                        ? Colors.red
                                        : (progress > 0.7
                                        ? Colors.orange
                                        : Colors.green),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '\$${totalSpent.toStringAsFixed(0)} / \$${budget.toStringAsFixed(0)} Spent',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyLarge,
                                  ),
                                ],
                              ),
                            ),
                            if (_totalEstimatedCost > 0)
                              ListTile(
                                leading: const Icon(
                                    Icons.lightbulb_outline,
                                    color: Colors.blueAccent),
                                title: const Text('AI Estimated Cost'),
                                subtitle: Text(
                                    '~\$${_totalEstimatedCost.toStringAsFixed(0)}'),
                              ),
                            ListTile(
                              leading: Icon(
                                  Icons.receipt_long_outlined,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primary),
                              title: const Text('Manage Expenses'),
                              trailing: const Icon(Icons.add),
                              onTap: () {
                                _showExpenseListDialog(expenseDocs);
                              },
                            ),
                          ],
                        );
                      },
                    ),
                    // --- End Live Budget Tracker ---

                    const Divider(height: 1),

                    // --- DURATION TILE ---
                    ListTile(
                      leading: const Icon(Icons.calendar_today_outlined,
                          color: Colors.blueAccent),
                      title: Text('${widget.itinerary.durationDays} days'),
                      subtitle: Text(
                          '${DateFormat.yMMMd().format(widget.itinerary.startDate)} - ${DateFormat.yMMMd().format(widget.itinerary.endDate)}'
                      ),
                    ),

                    // --- NEW: TRAVELERS TILE ---
                    ListTile(
                      leading: const Icon(Icons.person_outline,
                          color: Colors.purpleAccent),
                      title: const Text('Travelers'),
                      subtitle: Text(
                        '${widget.itinerary.travelers} ${widget.itinerary.travelers > 1 ? "people" : "person"}',
                      ),
                    ),
                    // --- END NEW TILE ---

                    ListTile(
                      leading: const Icon(Icons.explore_outlined,
                          color: Colors.orangeAccent),
                      title: const Text('Interests'),
                      subtitle: Padding(
                        padding:
                        const EdgeInsets.only(top: 8.0, bottom: 8.0),
                        child: Wrap(
                          spacing: 8.0,
                          runSpacing: 4.0,
                          children: widget.itinerary.interests
                              .map((interest) => Chip(label: Text(interest)))
                              .toList(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // --- END UPDATED CARD ---

            const SizedBox(height: 20),
            Center(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  textStyle: const TextStyle(fontSize: 18),
                ),
                onPressed: _isLoading ? null : _generateItinerary,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Generate AI Itinerary'),
              ),
            ),
            const SizedBox(height: 20),
            if (_isLoading)
              Center(
                child: Column(
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(
                      _statusMessage,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                ),
              )
            else if (_dailyPlans.isNotEmpty)
              _buildItineraryList()
            else
              const SizedBox.shrink(),
          ],
        ),
      ),
    );
  }

  // --- Show Expense List Dialog ---
  Future<void> _showExpenseListDialog(
      List<QueryDocumentSnapshot> expenseDocs) async {
    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Trip Expenses'),
          content: SizedBox(
            width: double.maxFinite,
            child: expenseDocs.isEmpty
                ? const Center(
              child: Text('No expenses added yet.'),
            )
                : ListView.builder(
              shrinkWrap: true,
              itemCount: expenseDocs.length,
              itemBuilder: (context, index) {
                final doc = expenseDocs[index];
                final data = doc.data() as Map<String, dynamic>;
                final String description =
                    data['description'] ?? 'No description';
                final double amount = (data['amount'] as num).toDouble();

                return ListTile(
                  title: Text(description),
                  trailing: Text('\$${amount.toStringAsFixed(2)}'),
                  onTap: () {
                    Navigator.of(context).pop(); // Close this dialog
                    // --- THIS IS THE TYPO FIX ---
                    _showAddExpenseDialog(
                      // --- END FIX ---
                      docId: doc.id,
                      currentDesc: description,
                      currentAmount: amount,
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              child: const Text('Close'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            FilledButton(
              child: const Text('Add Expense'),
              onPressed: () {
                Navigator.of(context).pop();
                _showAddExpenseDialog();
              },
            ),
          ],
        );
      },
    );
  }

  // --- Build Itinerary Day-by-Day List ---
  Widget _buildItineraryList() {
    if (_dailyPlans.first.containsKey('error')) {
      return Center(
        child: Text(
          'Error: ${_dailyPlans.first['error']}',
          style: const TextStyle(color: Colors.red),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _dailyPlans.length,
      itemBuilder: (context, index) {
        final dayPlan = _dailyPlans[index];
        final List<dynamic> activities = dayPlan['activities'] ?? [];

        double dailyEstimatedCost = 0.0;
        for (var activity in activities) {
          dailyEstimatedCost += (activity['estimated_cost'] ?? 0).toDouble();
        }

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8.0),
          child: ExpansionTile(
            title: Text(
              'Day ${dayPlan['day']}: ${dayPlan['title']}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            subtitle: Text(
              'Est. Cost: ~\$${dailyEstimatedCost.toStringAsFixed(0)}',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            initiallyExpanded: index == 0,
            children: [
              ...activities.map((activity) {
                final placeName = activity['place_name'] ?? 'No name';
                final estimatedCost =
                (activity['estimated_cost'] ?? 0).toDouble();
                return ListTile(
                  leading: const Icon(Icons.place, color: Colors.blueAccent),
                  title: Text(placeName),
                  subtitle: Text(
                      '${activity['time_of_day']}: ${activity['description']}'),
                  trailing: Text(
                    estimatedCost == 0
                        ? 'Free'
                        : '~\$${estimatedCost.toStringAsFixed(0)}',
                    style: TextStyle(
                        color: estimatedCost == 0
                            ? Colors.green
                            : Colors.grey.shade700,
                        fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    _onActivityTapped(placeName);
                  },
                );
              }).toList(),
            ],
          ),
        );
      },
    );
  }
}
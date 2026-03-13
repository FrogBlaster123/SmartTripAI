import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:smart_trip/itinerary_model.dart';
import 'package:smart_trip/profile_provider.dart';

class PreferencesScreen extends StatefulWidget {
  final Itinerary? itinerary; // Used for editing

  const PreferencesScreen({super.key, this.itinerary});

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  final _budgetController = TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;

  // --- NEW STATE VARIABLE ---
  double _travelers = 1.0; // Use double for Slider
  // --- END NEW STATE ---

  final Set<String> _selectedInterests = {};
  bool _isLoading = false;

  final List<String> _allInterests = [
    'Nature', 'Culture', 'Food', 'Adventure', 'Nightlife',
    'Shopping', 'History', 'Relaxation', 'Art'
  ];

  @override
  void initState() {
    super.initState();
    if (widget.itinerary != null) {
      final trip = widget.itinerary!;
      _locationController.text = trip.location;
      _budgetController.text = trip.budget.toStringAsFixed(0);
      _selectedInterests.addAll(trip.interests);
      _startDate = trip.startDate;
      _endDate = trip.endDate;
      // --- NEW: Pre-fill travelers ---
      _travelers = trip.travelers.toDouble();
      // --- END NEW ---
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime initial = isStartDate
        ? (_startDate ?? DateTime.now())
        : (_endDate ?? _startDate ?? DateTime.now());

    final DateTime first = isStartDate
        ? DateTime.now()
        : (_startDate ?? DateTime.now());

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );

    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _startDate = picked;
          if (_endDate != null && _endDate!.isBefore(_startDate!)) {
            _endDate = null;
          }
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _savePreferences() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a start and end date.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final int durationDays = _endDate!.difference(_startDate!).inDays + 1;

    if (durationDays <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('End date must be after start date.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    final user = FirebaseAuth.instance.currentUser;
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    if (user == null || profileProvider.activeProfile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error: Not logged in.')),
      );
      setState(() => _isLoading = false);
      return;
    }

    final tripData = {
      'location': _locationController.text,
      'budget': double.tryParse(_budgetController.text) ?? 0.0,
      'interests': _selectedInterests.toList(),
      'userId': user.uid,
      'durationDays': durationDays,
      'startDate': Timestamp.fromDate(_startDate!),
      'endDate': Timestamp.fromDate(_endDate!),
      // --- NEW: Save travelers ---
      'travelers': _travelers.toInt(),
      // --- END NEW ---
    };

    try {
      final docRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('profiles')
          .doc(profileProvider.activeProfile!.id)
          .collection('itineraries');

      if (widget.itinerary != null) {
        await docRef.doc(widget.itinerary!.id).update(tripData);
      } else {
        await docRef.add(tripData);
      }

      if (mounted) {
        Navigator.of(context).pop(); // Go back
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save trip: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.itinerary != null ? 'Edit Trip' : 'New Trip'),
        actions: [
          IconButton(
            icon: _isLoading
                ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save),
            onPressed: _isLoading ? null : _savePreferences,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              _buildTripDetailsCard(),
              const SizedBox(height: 24),
              _buildInterestsCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTripDetailsCard() {
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.location_city_outlined),
            title: TextFormField(
              controller: _locationController,
              decoration: const InputDecoration(
                labelText: 'Location',
                hintText: 'e.g., Tokyo, Japan',
                border: InputBorder.none,
              ),
              validator: (value) =>
              value == null || value.isEmpty ? 'Please enter a location' : null,
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: const Icon(Icons.attach_money_outlined),
            title: TextFormField(
              controller: _budgetController,
              decoration: const InputDecoration(
                labelText: 'Budget (\$)',
                prefixText: '\$',
                border: InputBorder.none,
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (value) =>
              value == null || value.isEmpty ? 'Please enter a budget' : null,
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: const Icon(Icons.calendar_today_outlined),
            title: Text(
              _startDate == null
                  ? 'Select Start Date'
                  : DateFormat.yMMMd().format(_startDate!),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _selectDate(context, true),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: const Icon(Icons.event_outlined), // Fixed icon
            title: Text(
              _endDate == null
                  ? 'Select End Date'
                  : DateFormat.yMMMd().format(_endDate!),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _selectDate(context, false),
            enabled: _startDate != null,
          ),
          // --- NEW: Traveler Slider ---
          const Divider(height: 1, indent: 16, endIndent: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                const Icon(Icons.person_outline, color: Colors.grey),
                const SizedBox(width: 16),
                Text(
                  'Travelers: ${_travelers.toInt()}',
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
          ),
          Slider(
            value: _travelers,
            min: 1.0,
            max: 20.0,
            divisions: 19, // (20 - 1)
            label: _travelers.toInt().toString(),
            onChanged: (double value) {
              setState(() {
                _travelers = value;
              });
            },
          ),
          // --- END NEW SLIDER ---
        ],
      ),
    );
  }

  Widget _buildInterestsCard() {
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Interests',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              children: _allInterests.map((interest) {
                final isSelected = _selectedInterests.contains(interest);
                return FilterChip(
                  label: Text(interest),
                  selected: isSelected,
                  onSelected: (bool selected) {
                    setState(() {
                      if (selected) {
                        _selectedInterests.add(interest);
                      } else {
                        _selectedInterests.remove(interest);
                      }
                    });
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
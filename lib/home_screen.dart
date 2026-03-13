import 'dart:ui'; // Required for the blur effect
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:smart_trip/itinerary_model.dart';
import 'package:smart_trip/itinerary_screen.dart';
import 'package:smart_trip/preferences_screen.dart';
import 'package:smart_trip/profile_screen.dart';
import 'package:provider/provider.dart';
import 'package:smart_trip/profile_model.dart';
import 'package:smart_trip/profile_provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  User? _user;
  ProfileProvider? _profileProvider;

  Stream<QuerySnapshot> _itinerariesStream = const Stream.empty();
  Profile? _currentStreamProfile;
  bool _isLoadingProfile = true;

  @override
  void initState() {
    super.initState();
    _user = _auth.currentUser;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // This method is called when the widget is first built
    // AND every time the Provider.of<ProfileProvider>(context)
    // detects a change (i.e., when notifyListeners() is called).

    final profileProvider = Provider.of<ProfileProvider>(context);

    // 1. Update our local instance of the provider
    if (_profileProvider != profileProvider) {
      _profileProvider = profileProvider;
    }

    // 2. Check if the provider is still loading its data
    if (profileProvider.isLoading) {
      if (!_isLoadingProfile) {
        setState(() {
          _isLoadingProfile = true;
        });
      }
      return; // Wait until it's loaded
    }

    // 3. The provider is loaded. Now we check if we need to update our stream.
    // We update if:
    //    a) We were previously in a loading state.
    //    b) The active profile has changed since the last time we set the stream.
    if (_isLoadingProfile ||
        _currentStreamProfile?.id != profileProvider.activeProfile?.id) {
      setState(() {
        _isLoadingProfile = false; // We are no longer loading
        _currentStreamProfile =
            profileProvider.activeProfile; // Track the new profile

        // --- THIS IS THE KEY ---
        // Set up the stream with the new, correct active profile
        _setupItineraryStream(profileProvider.activeProfile);
      });
    }
  }

  void _setupItineraryStream(Profile? activeProfile) {
    if (_user == null || activeProfile == null) {
      // Set to an empty stream if there's no user or profile
      setState(() {
        _itinerariesStream = const Stream.empty();
      });
      return;
    }

    setState(() {
      _itinerariesStream = FirebaseFirestore.instance
          .collection('users')
          .doc(_user!.uid)
          .collection('profiles')
          .doc(activeProfile.id)
          .collection('itineraries')
          .snapshots();
    });
  }

  void _onEditTrip(Itinerary itinerary) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: Provider.of<ProfileProvider>(context, listen: false),
          child: PreferencesScreen(itinerary: itinerary),
        ),
      ),
    );
  }

  Future<void> _onDeleteTrip(String docId) async {
    final activeProfile =
        Provider.of<ProfileProvider>(context, listen: false).activeProfile;
    if (_user == null || activeProfile == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_user!.uid)
          .collection('profiles')
          .doc(activeProfile.id)
          .collection('itineraries')
          .doc(docId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Trip deleted'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete trip: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_user == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in.')),
      );
    }

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (BuildContext context, bool innerBoxIsScrolled) {
          return <Widget>[
            SliverAppBar(
              title: const Text(
                'SmartTripAI',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 24,
                  fontFamily: 'Inter',
                ),
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.logout),
                  onPressed: () {
                    FirebaseAuth.instance.signOut();
                  },
                ),
              ],
              floating: true,
              snap: true,
              elevation: 0,
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              foregroundColor: Theme.of(context).textTheme.titleLarge?.color,
            ),
          ];
        },
        body: _isLoadingProfile
            ? const Center(child: CircularProgressIndicator())
            : StreamBuilder<QuerySnapshot>(
          // The stream variable is now correctly updated by didChangeDependencies
          stream: _itinerariesStream,
          builder: (BuildContext context,
              AsyncSnapshot<QuerySnapshot> snapshot) {
            if (snapshot.hasError) {
              return const Center(
                  child:
                  Text('Error loading trips. Please try again.'));
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.data == null || snapshot.data!.docs.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(20.0),
                  child: Text(
                    'You have no upcoming trips. \nClick the "+" button to plan one!',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return _buildItineraryList(snapshot.data!.docs);
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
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

      // --- THIS SECTION IS UPDATED ---
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8.0,
        child: SizedBox(
          height: 60,
          child: Row(
            // 1. Changed to spaceAround for better balance
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              // Left side icon (Home button)
              IconButton(
                // 2. Made icon slightly larger
                iconSize: 28.0,
                icon: const Icon(Icons.home),
                onPressed: () {
                  // We are already on the home screen
                },
              ),
              // Right side icon (Profile button)
              IconButton(
                // 3. Made icon slightly larger
                iconSize: 28.0,
                icon: const Icon(Icons.person_outline),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChangeNotifierProvider.value(
                        value:
                        Provider.of<ProfileProvider>(context, listen: false),
                        child: const ProfileScreen(),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      // --- END UPDATED SECTION ---
    );
  }

  Widget _buildItineraryList(List<QueryDocumentSnapshot> docs) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      itemCount: docs.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(0, 8.0, 0, 16.0),
            child: Text(
              'My Trips',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          );
        }

        final docIndex = index - 1;
        final doc = docs[docIndex];
        final itinerary = Itinerary.fromFirestore(doc);

        // Using a more reliable image placeholder URL for testing.
        // We use the doc ID to get a unique (but random) image per card.
        final imageUrl = 'https://picsum.photos/800/600?random=${docIndex}';

        return Dismissible(
          key: Key(itinerary.id),
          direction: DismissDirection.endToStart,
          background: Container(
            color: Colors.red,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          onDismissed: (direction) {
            _onDeleteTrip(itinerary.id);
          },
          child: Card(
            margin: const EdgeInsets.only(bottom: 24.0),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.0)),
            elevation: 8.0,
            child: InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChangeNotifierProvider.value(
                      value:
                      Provider.of<ProfileProvider>(context, listen: false),
                      child: ItineraryScreen(itinerary: itinerary),
                    ),
                  ),
                );
              },
              child: Stack(
                alignment: Alignment.bottomLeft,
                children: [
                  Hero(
                    tag: itinerary.id,
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      height: 250,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        height: 250,
                        color: Colors.grey[300],
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (context, url, error) => Container(
                        height: 250,
                        color: Colors.grey[300],
                        child: const Center(
                            child: Icon(Icons.image_not_supported,
                                color: Colors.grey)),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withOpacity(0.7),
                            Colors.transparent
                          ],
                          begin: Alignment.bottomCenter,
                          end: Alignment.center,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                itinerary.location,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${itinerary.durationDays} days · \$${itinerary.budget.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.4),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.edit, color: Colors.white),
                            onPressed: () {
                              _onEditTrip(itinerary);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}


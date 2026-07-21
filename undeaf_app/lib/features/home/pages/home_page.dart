import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:undeaf/features/home/pages/contacts_page.dart';
import 'package:undeaf/features/home/pages/sensors_page.dart';
import 'package:undeaf/features/home/pages/settings_page.dart';
import 'package:undeaf/features/home/pages/warning_page.dart'; // <--- Import your new WarningPage

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  List<Map<String, dynamic>> sensors = [];
  bool isLoading = true;
  StreamSubscription<DatabaseEvent>? _userSensorsSubscription;
  Map<String, StreamSubscription<DatabaseEvent>> _sensorDataSubscriptions = {};

  // Track if a warning page is currently open to avoid multiple pushes
  bool _isWarningPageOpen = false;

  @override
  void initState() {
    super.initState();
    _startListeningToUserSensors();
  }

  void _startListeningToUserSensors() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        isLoading = false;
      });
      return;
    }

    final uid = user.uid;
    final userSensorsRef = FirebaseDatabase.instance.ref('users/$uid/sensors');

    _userSensorsSubscription = userSensorsRef.onValue.listen((event) {
      final snapshot = event.snapshot;
      if (snapshot.exists) {
        final sensorsMap = Map<String, dynamic>.from(snapshot.value as Map);
        List<Map<String, dynamic>> fetchedSensorsMetadata = [];

        // Clean up old subscriptions (important to prevent memory leaks and duplicate listeners)
        _sensorDataSubscriptions.values.forEach((sub) => sub.cancel());
        _sensorDataSubscriptions.clear();

        for (var sensorId in sensorsMap.keys) {
          final sensorMeta = Map<String, dynamic>.from(sensorsMap[sensorId]);
          final name = sensorMeta['name'] ?? 'Unnamed Sensor';

          fetchedSensorsMetadata.add({
            'id': sensorId,
            'name': name,
            // Initial dummy values, actual data will come from sensor_data stream
            'status': 'Loading...',
            'statusColor': Colors.grey,
            'temp': 0.0,
            'humidity': 0.0,
            'image': Icons.sensors,
          });

          // Start listening to individual sensor data
          final dataRef =
              FirebaseDatabase.instance.ref('sensor_data/$sensorId');
          _sensorDataSubscriptions[sensorId] =
              dataRef.onValue.listen((dataEvent) {
            final dataSnap = dataEvent.snapshot;
            if (dataSnap.exists) {
              final data = Map<String, dynamic>.from(dataSnap.value as Map);
              final bool fireDetected = data['fire_detected'] == true;
              final String status = fireDetected ? 'Danger' : 'Safe';
              final Color statusColor =
                  fireDetected ? Colors.red : Colors.green;
              final temp = (data['temperature'] as num?)?.toDouble() ?? 0.0;
              final humidity = (data['humidity'] as num?)?.toDouble() ?? 0.0;

              // Find and update the specific sensor in the list
              setState(() {
                final index = sensors.indexWhere((s) => s['id'] == sensorId);
                if (index != -1) {
                  sensors[index] = {
                    'id': sensorId,
                    'name': name,
                    'status': status,
                    'statusColor': statusColor,
                    'temp': temp,
                    'humidity': humidity,
                    'image': Icons.sensors,
                  };
                } else {
                  // This case should ideally not happen if userSensorsRef is processed first,
                  // but adding for robustness.
                  sensors.add({
                    'id': sensorId,
                    'name': name,
                    'status': status,
                    'statusColor': statusColor,
                    'temp': temp,
                    'humidity': humidity,
                    'image': Icons.sensors,
                  });
                }
                isLoading = false; // Data is now loading for individual sensors
              });

              // --- New: Check for Danger status and navigate ---
              if (fireDetected && !_isWarningPageOpen) {
                _isWarningPageOpen =
                    true; // Set flag to prevent multiple pushes
                Navigator.of(context)
                    .push(
                  MaterialPageRoute(
                    builder: (context) => WarningPage(
                      sensorId: sensorId,
                      sensorName: name,
                    ),
                  ),
                )
                    .then((_) {
                  // This callback is executed when the WarningPage is popped
                  _isWarningPageOpen = false; // Reset flag when page is closed
                });
              }
              // --- End New ---
            } else {
              // If sensor data does not exist, update status accordingly
              setState(() {
                final index = sensors.indexWhere((s) => s['id'] == sensorId);
                if (index != -1) {
                  sensors[index]['status'] = 'No Data';
                  sensors[index]['statusColor'] = Colors.grey;
                  sensors[index]['temp'] = 0.0;
                  sensors[index]['humidity'] = 0.0;
                }
              });
            }
          }, onError: (error) {
            print("Error listening to sensor data for $sensorId: $error");
            setState(() {
              final index = sensors.indexWhere((s) => s['id'] == sensorId);
              if (index != -1) {
                sensors[index]['status'] = 'Error';
                sensors[index]['statusColor'] = Colors.orange;
              }
            });
          });
        }

        // Update sensors list with metadata, data will be updated by individual streams
        setState(() {
          sensors = fetchedSensorsMetadata;
          isLoading = false; // initial load complete for metadata
        });

        if (fetchedSensorsMetadata.isEmpty) {
          setState(() {
            isLoading = false;
          });
        }
      } else {
        // No sensors found for the user
        setState(() {
          sensors = [];
          isLoading = false;
        });
        _sensorDataSubscriptions.values.forEach((sub) => sub.cancel());
        _sensorDataSubscriptions.clear();
      }
    }, onError: (error) {
      print("Error listening to user sensors: $error");
      setState(() {
        isLoading = false;
        sensors = [];
      });
    });
  }

  @override
  void dispose() {
    _userSensorsSubscription?.cancel();
    _sensorDataSubscriptions.values.forEach((sub) => sub.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final overallStatus =
        sensors.any((s) => s['status'] == 'Danger') ? 'DANGER' : 'NORMAL';
    final overallColor = overallStatus == 'DANGER'
        ? Colors.yellow.shade600
        : Colors.green.shade100;

    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 233, 240, 247),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(100),
                bottomRight: Radius.circular(100),
              ),
              child: Container(
                height: 220,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blue, Colors.teal.shade200],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 30,
            left: 0,
            right: 0,
            child: Column(
              children: [
                // You might want to fetch and display the actual user's name here
                // instead of a static 'name'. This would typically come from
                // Firebase Authentication (User.displayName) or a 'users/$uid/profile' node.
                const Text(
                  'Welcome, User', // Changed to static 'User' for example
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  overallStatus,
                  style: GoogleFonts.montserrat(
                    fontSize: 52,
                    fontWeight: FontWeight.w900,
                    color: overallColor,
                    letterSpacing: 2,
                  ),
                )
              ],
            ),
          ),
          Positioned.fill(
            top: 160,
            bottom: 80,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _navBox(Icons.shield, "Sensors"),
                      const SizedBox(width: 20),
                      _navBox(Icons.contact_emergency, "Contacts"),
                      const SizedBox(width: 20),
                      _navBox(Icons.settings, "Settings"),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Expanded(
                    child: isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : sensors.isEmpty
                            ? const Center(child: Text("No sensors found"))
                            : GridView.builder(
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 20,
                                  mainAxisSpacing: 20,
                                  childAspectRatio: 0.8,
                                ),
                                itemCount: sensors.length,
                                itemBuilder: (context, index) {
                                  final sensor = sensors[index];
                                  return _sensorCard(
                                    name: sensor['name'],
                                    status: sensor['status'],
                                    statusColor: sensor['statusColor'],
                                    temp: sensor['temp'],
                                    humidity: sensor['humidity'],
                                    image: sensor['image'],
                                  );
                                },
                              ),
                  ),
                ],
              ),
            ),
          )
        ],
      ),
      bottomNavigationBar: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(30),
          topRight: Radius.circular(30),
        ),
        child: BottomNavigationBar(
          backgroundColor: Colors.white.withOpacity(0.9),
          selectedItemColor: Colors.blue[300],
          unselectedItemColor: Colors.grey.shade500,
          selectedFontSize: 14,
          unselectedFontSize: 12,
          iconSize: 30,
          type: BottomNavigationBarType.fixed,
          currentIndex: _currentIndex,
          elevation: 10,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });

            switch (index) {
              case 1:
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SensorsPage()),
                );
                break;
              case 2:
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ContactsPage()),
                );
                break;
              default:
                break;
            }
          },
          items: const [
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(top: 14),
                child: Icon(Icons.home_rounded),
              ),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(top: 14),
                child: Icon(Icons.shield_rounded),
              ),
              label: 'Sensors',
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(top: 14),
                child: Icon(Icons.contact_emergency),
              ),
              label: 'Contacts',
            ),
          ],
        ),
      ),
    );
  }

  Widget _navBox(IconData icon, String label) {
    Widget pageToNavigate;
    switch (label) {
      case "Sensors":
        pageToNavigate = const SensorsPage();
        break;
      case "Contacts":
        pageToNavigate = const ContactsPage();
        break;
      case "Settings":
        pageToNavigate = const SettingsPage();
        break;
      default:
        pageToNavigate = const Text("Page not found");
        break;
    }

    return Expanded(
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => pageToNavigate),
          );
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
            child: Container(
              height: 80,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.4)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white),
                  const SizedBox(height: 6),
                  Text(label, style: const TextStyle(color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sensorCard({
    required String name,
    required String status,
    required Color statusColor,
    required double temp,
    required double humidity,
    required IconData image,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color.fromARGB(217, 247, 250, 255),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 5),
          )
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(image, size: 36, color: statusColor),
          const SizedBox(height: 8),
          Text(
            name,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            status,
            style: TextStyle(
              color: statusColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text("Temp: ${temp.toStringAsFixed(2)}°C"),
          Text("Humidity: ${humidity.toStringAsFixed(1)}%"),
        ],
      ),
    );
  }
}

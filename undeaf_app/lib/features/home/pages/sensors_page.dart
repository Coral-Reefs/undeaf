import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:undeaf/features/home/pages/add_sensors_page.dart';
import 'package:undeaf/features/home/pages/contacts_page.dart';
import 'package:undeaf/features/home/pages/home_page.dart';
import 'package:undeaf/features/home/pages/qr_page.dart';

class SensorsPage extends StatefulWidget {
  const SensorsPage({super.key});

  @override
  State<SensorsPage> createState() => _SensorsPageState();
}

class _SensorsPageState extends State<SensorsPage> {
  int _currentIndex = 1;
  final DatabaseReference dbRef = FirebaseDatabase.instance.ref();

  void _scanQRCode() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const QRViewPage()),
    );

    if (result != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
            builder: (context) => AddSensorPage(sensorId: result)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 233, 240, 247),
      body: uid == null
          ? const Center(child: Text("Not logged in"))
          : Stack(
              children: [
                // 🌈 Curved gradient background from bottom
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: ClipPath(
                    clipper: TopCurveClipper(),
                    child: Container(
                      height: MediaQuery.of(context).size.height * 0.8,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.teal.shade300, Colors.blueAccent],
                          begin: Alignment.bottomLeft,
                          end: Alignment.topRight,
                        ),
                      ),
                    ),
                  ),
                ),

                // 📦 Content
                Padding(
                  padding: const EdgeInsets.fromLTRB(50, 50, 50, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Sensors",
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // ➕ Add Sensor Button
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(230),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: _scanQRCode,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 24, vertical: 14),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.add, color: Colors.black),
                                  SizedBox(width: 8),
                                  Text(
                                    "Add Sensor",
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.black87,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),

                      // 📋 Sensor List from Realtime Database
                      Expanded(
                        child: StreamBuilder<DatabaseEvent>(
                          stream: dbRef.child('users/$uid/sensors').onValue,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Center(
                                  child: CircularProgressIndicator());
                            }

                            if (!snapshot.hasData ||
                                snapshot.data!.snapshot.value == null) {
                              return const Center(
                                  child: Text("No sensors found."));
                            }

                            final sensorIdsMap = Map<String, dynamic>.from(
                              snapshot.data!.snapshot.value as Map,
                            );
                            final sensorIds = sensorIdsMap.keys.toList();

                            return ListView.builder(
                              itemCount: sensorIds.length,
                              itemBuilder: (context, index) {
                                final sensorId = sensorIds[index];

                                return FutureBuilder<DatabaseEvent>(
                                  future: dbRef
                                      .child(
                                          'users/$uid/sensors/$sensorId/name')
                                      .once(),
                                  builder: (context, nameSnapshot) {
                                    if (!nameSnapshot.hasData ||
                                        nameSnapshot.data!.snapshot.value ==
                                            null) {
                                      return const SizedBox();
                                    }

                                    final sensorName = nameSnapshot
                                        .data!.snapshot.value
                                        .toString();

                                    return StreamBuilder<DatabaseEvent>(
                                      stream: dbRef
                                          .child('sensor_data/$sensorId')
                                          .onValue,
                                      builder: (context, dataSnapshot) {
                                        if (!dataSnapshot.hasData ||
                                            dataSnapshot.data!.snapshot.value ==
                                                null) {
                                          return const SizedBox();
                                        }

                                        final sensorData =
                                            Map<String, dynamic>.from(
                                          dataSnapshot.data!.snapshot.value
                                              as Map,
                                        );

                                        return Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 20),
                                          child: _sensorCard(
                                            icon: Icons.sensors,
                                            name: sensorName,
                                            temperature:
                                                sensorData['temperature']
                                                        ?.toDouble() ??
                                                    0.0,
                                            humidity: sensorData['humidity']
                                                    ?.toInt() ??
                                                0,
                                          ),
                                        );
                                      },
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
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
              case 0:
                Navigator.push(context,
                    MaterialPageRoute(builder: (context) => const HomePage()));
                break;
              case 2:
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const ContactsPage()));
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

  Widget _sensorCard({
    required IconData icon,
    required String name,
    required double temperature,
    required int humidity,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.3)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 40, color: Colors.white),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Temperature:  ${temperature.toStringAsFixed(2)}°C",
                      style: const TextStyle(color: Colors.white70),
                    ),
                    Text(
                      "Humidity: ${humidity.toStringAsFixed(2)}%",
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TopCurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height * 0.2);
    path.quadraticBezierTo(
      size.width * 0.5,
      0,
      size.width,
      size.height * 0.2,
    );
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

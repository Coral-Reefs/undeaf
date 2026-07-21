// lib/features/home/pages/warning_page.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vibration/vibration.dart';

class WarningPage extends StatefulWidget {
  final String? sensorId;
  final String? sensorName;

  const WarningPage({super.key, this.sensorId, this.sensorName});

  @override
  State<WarningPage> createState() => _WarningPageState();
}

class _WarningPageState extends State<WarningPage> {
  final DatabaseReference dbRef = FirebaseDatabase.instance.ref();
  List<Map<String, dynamic>> _emergencyContacts = [];
  bool _isLoadingContacts = true;

  @override
  void initState() {
    super.initState();
    _fetchEmergencyContacts();
    _triggerVibration();
    _fetchUserAddress();
  }

  void _triggerVibration() async {
    if (await Vibration.hasVibrator()) {
      Vibration.vibrate(duration: 2000);
    } else {
      print("Device does not have a vibrator or permission denied.");
    }
  }

  @override
  void dispose() {
    Vibration.cancel();
    super.dispose();
  }

  Future<void> _fetchEmergencyContacts() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _isLoadingContacts = false;
        });
      }
      print("WarningPage: User not logged in. Cannot fetch contacts.");
      return;
    }

    final uid = user.uid;
    try {
      final snapshot = await dbRef.child('users/$uid/contacts').get();
      if (snapshot.exists && snapshot.value != null) {
        final contactsMap = Map<String, dynamic>.from(snapshot.value as Map);
        final List<Map<String, dynamic>> fetchedContacts = [];
        contactsMap.forEach((key, value) {
          fetchedContacts.add({'id': key, ...Map<String, dynamic>.from(value)});
        });
        if (mounted) {
          setState(() {
            _emergencyContacts = fetchedContacts;
            _isLoadingContacts = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _emergencyContacts = [];
            _isLoadingContacts = false;
          });
        }
        print("WarningPage: No emergency contacts found.");
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingContacts = false;
        });
      }
      print("WarningPage: Error fetching emergency contacts: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load emergency contacts: $e')),
      );
    }
  }

  String? _userAddress;

  Future<void> _fetchUserAddress() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final uid = user.uid;
    try {
      final snapshot = await dbRef.child('users/$uid/profile/address').get();
      if (snapshot.exists && snapshot.value != null) {
        setState(() {
          _userAddress = snapshot.value.toString();
        });
      }
    } catch (e) {
      print("Failed to fetch user address: $e");
    }
  }

  void _callAndMessageEmergencyContacts() async {
    if (_emergencyContacts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No emergency contacts to alert.')),
      );
      return;
    }

    // Stop vibration after the button is pressed
    Vibration.cancel();

    // 1. Attempt to call the FIRST emergency contact
    final primaryContact = _emergencyContacts.first;
    final String? primaryPhoneNumber = primaryContact['phoneNumber'];
    final String? primaryContactName = primaryContact['name'];

    if (primaryPhoneNumber != null && primaryPhoneNumber.isNotEmpty) {
      final Uri callUri = Uri(
        scheme: 'tel',
        path: primaryPhoneNumber.replaceAll(RegExp(r'[^\d+]'), ''),
      );
      try {
        if (await canLaunchUrl(callUri)) {
          await launchUrl(callUri);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    'Attempting to call ${primaryContactName ?? "primary contact"}...')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    'Could not launch dialer for ${primaryContactName ?? "primary contact"}')),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Error calling ${primaryContactName ?? "primary contact"}: $e')),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Primary contact has no valid phone number to call.')),
      );
    }

    // Give a small pause before preparing messages to avoid overwhelming the system
    await Future.delayed(const Duration(seconds: 2));

    // 2. Prepare and launch SMS for ALL emergency contacts
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Preparing emergency messages for all contacts...')),
    );
    final user = FirebaseAuth.instance.currentUser;
    final String userName = user?.displayName ?? "User";

    // Define the emergency message
    String emergencyMessage =
        "EMERGENCY ALERT! This is an automated message from Undeaf app. "
        "A potential danger has been detected for $userName.";

    if (_userAddress != null && _userAddress!.isNotEmpty) {
      emergencyMessage += "\nLocation: $_userAddress";
    }

    // Optional: Add sensor details if available
    if (widget.sensorName != null && widget.sensorId != null) {
      emergencyMessage +=
          " Detected by sensor: ${widget.sensorName} (ID: ${widget.sensorId}).";
    }

    // For simplicity and compatibility, we'll launch a separate SMS intent for each.
    // User will have to press send for each message in the messaging app.
    int messagesPrepared = 0;
    for (var contact in _emergencyContacts) {
      final String? phoneNumber = contact['phoneNumber'];
      if (phoneNumber != null && phoneNumber.isNotEmpty) {
        final Uri smsUri = Uri(
          scheme: 'sms',
          path: phoneNumber.replaceAll(RegExp(r'[^\d+]'), ''),
          queryParameters: {'body': emergencyMessage},
        );
        try {
          // Check if SMS can be launched before attempting
          if (await canLaunchUrl(smsUri)) {
            await launchUrl(smsUri);
            messagesPrepared++;
            // Adding a small delay between launching SMS apps to prevent issues
            await Future.delayed(const Duration(milliseconds: 500));
          } else {
            print(
                "Could not launch SMS for ${contact['name'] ?? 'Unnamed'} at $phoneNumber");
          }
        } catch (e) {
          print("Error launching SMS for ${contact['name'] ?? 'Unnamed'}: $e");
        }
      }
    }

    if (messagesPrepared > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                '$messagesPrepared messages prepared. Please open your messaging app to send them.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No valid phone numbers found to send messages.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.red.shade900,
      appBar: AppBar(
        title: Text(
          'EMERGENCY WARNING!',
          style: GoogleFonts.montserrat(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.red.shade900,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Colors.white,
                size: 150,
              ),
              const SizedBox(height: 30),
              Text(
                'IMMEDIATE ATTENTION REQUIRED!',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 20),
              if (widget.sensorName != null && widget.sensorId != null)
                Text(
                  'Potential danger detected by ${widget.sensorName ?? 'Unnamed Sensor'} (ID: ${widget.sensorId}).',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.montserrat(
                    fontSize: 20,
                    color: Colors.white70,
                  ),
                ),
              const SizedBox(height: 20),
              Text(
                'Please check the sensor readings and take necessary action.',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 40),
              _isLoadingContacts
                  ? const CircularProgressIndicator(color: Colors.white)
                  : _emergencyContacts.isEmpty
                      ? Text(
                          'No emergency contacts saved. Please add them in the Contacts tab.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.montserrat(
                            fontSize: 16,
                            color: Colors.white70,
                          ),
                        )
                      : ElevatedButton.icon(
                          onPressed:
                              _callAndMessageEmergencyContacts, // Call this new method
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 30, vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                            elevation: 5,
                          ),
                          icon: const Icon(Icons.call),
                          label: const Text(
                            'Call & Message Contacts', // Changed button label
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () {
                  Vibration.cancel();
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.red.shade900,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                icon: const Icon(Icons.arrow_back),
                label: const Text(
                  'Go Back',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:undeaf/features/home/pages/home_page.dart';
import 'package:undeaf/features/home/pages/sensors_page.dart';

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  int _currentIndex = 2;
  final DatabaseReference dbRef = FirebaseDatabase.instance.ref();

  @override
  void dispose() {
    super.dispose();
  }

  // Function to pick a contact from the device
  void _pickContact() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You must be logged in to add contacts.')),
      );
      return;
    }

    // Request permissions first
    // CORRECTED: Use requestPermission()
    if (await FlutterContacts.requestPermission()) {
      try {
        // CORRECTED: Use openExternalContactPicker()
        final Contact? contact = await FlutterContacts.openExternalPick();

        if (contact != null) {
          final String? phoneNumber =
              contact.phones.isNotEmpty ? contact.phones.first.number : null;
          final String contactName = contact.displayName;

          if (phoneNumber != null && phoneNumber.isNotEmpty) {
            _addContactToDatabase(contactName, phoneNumber);
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Selected contact has no phone number.')),
            );
          }
        }
      } catch (e) {
        print("Error picking contact: $e");
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Failed to pick contact. Please ensure permissions are granted.')),
        );
      }
    } else {
      // Permissions denied
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Contacts permission denied. Cannot pick contact.')),
      );
      // Optionally, guide the user to app settings
      // openAppSettings(); // from permission_handler package if you use it
    }
  }

  // Modified to take name and number directly
  void _addContactToDatabase(String contactName, String phoneNumber) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return; // Should already be handled by _pickContact

    final uid = user.uid;

    try {
      // Push generates a unique ID for each new contact
      await dbRef.child('users/$uid/contacts').push().set({
        'name': contactName,
        'phoneNumber': phoneNumber, // <--- New: Save phone number
        'timestamp': ServerValue.timestamp,
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Contact "$contactName" added successfully!')),
      );
    } catch (e) {
      print("Error adding contact: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add contact: $e')),
      );
    }
  }

  // Function to delete a contact from Firebase Realtime Database
  void _deleteContact(String contactId, String contactName) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('You must be logged in to delete contacts.')),
      );
      return;
    }

    final uid = user.uid;

    final bool confirmDelete = await showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Delete Contact'),
              content: Text('Are you sure you want to delete "$contactName"?'),
              actions: <Widget>[
                TextButton(
                  child: const Text('Cancel'),
                  onPressed: () {
                    Navigator.of(context).pop(false);
                  },
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  child: const Text('Delete',
                      style: TextStyle(color: Colors.white)),
                  onPressed: () {
                    Navigator.of(context).pop(true);
                  },
                ),
              ],
            );
          },
        ) ??
        false;

    if (confirmDelete) {
      try {
        await dbRef.child('users/$uid/contacts/$contactId').remove();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Contact "$contactName" deleted successfully!')),
        );
      } catch (e) {
        print("Error deleting contact: $e");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete contact: $e')),
        );
      }
    }
  }

  // Function to make a phone call
  void _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: phoneNumber.replaceAll(
          RegExp(r'[^\d+]'), ''), // Clean number for dialer
    );
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not launch dialer for $phoneNumber')),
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 50, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Emergency Contacts",
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 20),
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
                            onTap: _pickContact,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 24, vertical: 14),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.person_add, color: Colors.black),
                                  SizedBox(width: 8),
                                  Text(
                                    "Add Emergency Contact",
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
                      Expanded(
                        child: StreamBuilder<DatabaseEvent>(
                          stream: dbRef.child('users/$uid/contacts').onValue,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Center(
                                  child: CircularProgressIndicator());
                            }

                            if (!snapshot.hasData ||
                                snapshot.data!.snapshot.value == null) {
                              return const Center(
                                  child:
                                      Text("No emergency contacts added yet."));
                            }

                            final contactsMap = Map<String, dynamic>.from(
                                snapshot.data!.snapshot.value as Map);

                            final List<Map<String, dynamic>> contacts = [];
                            contactsMap.forEach((key, value) {
                              contacts.add({
                                'id': key,
                                ...Map<String, dynamic>.from(value)
                              });
                            });

                            return ListView.builder(
                              itemCount: contacts.length,
                              itemBuilder: (context, index) {
                                final contact = contacts[index];
                                final String contactId = contact['id'];
                                final String name =
                                    contact['name'] ?? 'Unnamed Contact';
                                final String phoneNumber =
                                    contact['phoneNumber'] ?? 'N/A';

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _contactCard(
                                    contactId: contactId,
                                    icon: Icons.person,
                                    name: name,
                                    phoneNumber: phoneNumber,
                                    onDelete: () =>
                                        _deleteContact(contactId, name),
                                    onCall: () => _makePhoneCall(phoneNumber),
                                  ),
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
                Navigator.pushReplacement(context,
                    MaterialPageRoute(builder: (context) => const HomePage()));
                break;
              case 1:
                Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const SensorsPage()));
                break;
              case 2:
                // Already on ContactsPage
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

  Widget _contactCard({
    required String contactId,
    required IconData icon,
    required String name,
    required String phoneNumber,
    required VoidCallback onDelete,
    required VoidCallback onCall,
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
                      "Phone: $phoneNumber",
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              // Call Button
              IconButton(
                icon: const Icon(Icons.phone, color: Colors.greenAccent),
                onPressed: onCall,
              ),
              // Delete Button
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.redAccent),
                onPressed: onDelete,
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

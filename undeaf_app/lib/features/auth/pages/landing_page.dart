import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:undeaf/features/auth/pages/signin_page.dart';
import 'package:undeaf/shared/widgets/BlobCircle.dart';

class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffe5f2fd),
      body: Stack(
        children: [
          // 🌈 Gradient blobs
          const Positioned(
            top: -100,
            left: -100,
            child: BlobCircle(
              size: 300,
              colors: [Color(0xFFB388FF), Color(0xFF8C9EFF)],
            ),
          ),
          const Positioned(
            bottom: -100,
            right: -80,
            child: BlobCircle(
              size: 250,
              colors: [Color(0xFF81D4FA), Color(0xFFB3E5FC)],
            ),
          ),

          // 🧊 Global blur effect
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
              child: const SizedBox(),
            ),
          ),

          // 📱 Content
          SafeArea(
            child: SizedBox.expand(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(),

                  // 🛡️ Shield icon
                  Icon(
                    Icons.shield_rounded,
                    size: 120,
                    color: Colors.blue[300],
                  ),
                  const SizedBox(height: 20),

                  // 🔤 Title
                  Text(
                    'Un-deaf Pocket',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue[300],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // ✨ Tagline
                  Text(
                    'Safety that speaks for everyone',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.blue[300],
                    ),
                  ),

                  const Spacer(),

                  // 🔘 Glass button
                  Padding(
                    padding: const EdgeInsets.only(bottom: 40.0),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // 🎨 Gradient border behind
                        Container(
                          width: 200,
                          height: 55,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomLeft,
                              end: Alignment.topRight,
                              colors: [
                                Colors.blue.shade100,
                                Colors.blue.shade300,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(40),
                          ),
                        ),

                        // 🧊 Glass button with blur (inner container)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(40),
                          child: Container(
                            width: 196, // Slightly smaller to reveal border
                            height: 51,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(40),
                            ),
                            child: TextButton(
                              onPressed: () {
                                Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (context) => SignInPage()));
                              },
                              child: const Text(
                                'Get Started',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

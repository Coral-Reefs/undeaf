import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  Future<bool> isLoggedIn() async {
    final user = FirebaseAuth.instance.currentUser;
    return user != null;
  }
}

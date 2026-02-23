import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  /// Sign in with Google
  Future<User?> signInWithGoogle() async {
    try {
      // Trigger the Google Sign-In flow
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        // User cancelled the sign-in
        return null;
      }

      // Obtain the auth details from the request
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // Create a new credential
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Sign in to Firebase with the credential
      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      final User? user = userCredential.user;

      if (user != null) {
        // Save user info to SharedPreferences
        await _saveUserInfo(user);
      }

      return user;
    } catch (e) {
      print('Error signing in with Google: $e');
      rethrow;
    }
  }

  /// Save user info to SharedPreferences
  Future<void> _saveUserInfo(User user) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Extract display name from Google account
      String displayName = user.displayName ?? 'Google User';
      String? email = user.email;

      // Generate a username from the email or display name
      String username = displayName.toLowerCase().replaceAll(' ', '_');
      if (username.isEmpty) {
        username = 'user_${user.uid.substring(0, 8)}';
      }

      await prefs.setString('username', username);
      await prefs.setString('email', email ?? '');
      await prefs.setString('userId', user.uid);
      await prefs.setString('profilePicture', user.photoURL ?? '');
      await prefs.setBool('isLoggedIn', true);
      await prefs.setBool('isGoogleSignIn', true);

      print('✅ Google user info saved to SharedPreferences');
    } catch (e) {
      print('Error saving user info: $e');
    }
  }

  /// Sign out from Google and Firebase
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
      await _auth.signOut();

      // Clear SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      print('✅ User signed out successfully');
    } catch (e) {
      print('Error signing out: $e');
      rethrow;
    }
  }

  /// Check if user is currently signed in
  Future<User?> getCurrentUser() async {
    return _auth.currentUser;
  }

  /// Check if user is signed in with Google
  Future<bool> isGoogleSignedIn() async {
    final GoogleSignInAccount? currentUser = _googleSignIn.currentUser;
    return currentUser != null;
  }
}

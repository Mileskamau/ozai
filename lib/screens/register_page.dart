// ignore_for_file: avoid_print, use_build_context_synchronously, deprecated_member_use, unnecessary_null_comparison, unused_local_variable

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:firebase_database/firebase_database.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'home_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _acceptTerms = false;
  bool _checkingUsername = false;
  bool _isUsernameAvailable = true;
  String _selectedCountryCode = '+254';
  final _formKey = GlobalKey<FormState>();
  final firebase_auth.FirebaseAuth _auth = firebase_auth.FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  final SupabaseClient _supabase = Supabase.instance.client;

  Timer? _debounceTimer;

  // Common country codes
  final List<Map<String, String>> _countryCodes = [
    {'code': '+254', 'name': 'KE', 'flag': '🇰🇪'},
    {'code': '+1', 'name': 'US', 'flag': '🇺🇸'},
    {'code': '+44', 'name': 'UK', 'flag': '🇬🇧'},
    {'code': '+91', 'name': 'IN', 'flag': '🇮🇳'},
    {'code': '+86', 'name': 'CN', 'flag': '🇨🇳'},
    {'code': '+81', 'name': 'JP', 'flag': '🇯🇵'},
    {'code': '+49', 'name': 'DE', 'flag': '🇩🇪'},
    {'code': '+33', 'name': 'FR', 'flag': '🇫🇷'},
    {'code': '+61', 'name': 'AU', 'flag': '🇦🇺'},
    {'code': '+971', 'name': 'AE', 'flag': '🇦🇪'},
    {'code': '+966', 'name': 'SA', 'flag': '🇸🇦'},
  ];

  @override
  void initState() {
    super.initState();
    _usernameController.addListener(_onUsernameChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _usernameController.removeListener(_onUsernameChanged);
    _usernameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onUsernameChanged() {
    final username = _usernameController.text.trim();
    if (username.length >= 3) {
      _debounceUsernameCheck(username);
    } else {
      if (mounted) {
        setState(() {
          _isUsernameAvailable = true;
          _checkingUsername = false;
        });
      }
    }
  }

  void _debounceUsernameCheck(String username) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 800), () {
      _checkUsernameAvailability(username);
    });
  }

  Future<void> _checkUsernameAvailability(String username) async {
    if (!mounted) return;

    setState(() {
      _checkingUsername = true;
    });

    try {
      // Check in Firebase Realtime Database
      final firebaseSnapshot = await _database
          .child('users')
          .orderByChild('username')
          .equalTo(username)
          .once();

      // Check in Supabase
      final supabaseResponse = await _supabase
          .from('profiles')
          .select()
          .eq('username', username)
          .maybeSingle();

      final bool isAvailable =
          !firebaseSnapshot.snapshot.exists && supabaseResponse == null;

      if (mounted) {
        setState(() {
          _isUsernameAvailable = isAvailable;
          _checkingUsername = false;
        });
      }
    } catch (e) {
      print('Error checking username availability: $e');
      if (mounted) {
        setState(() {
          _checkingUsername = false;
          _isUsernameAvailable = true;
        });
      }
    }
  }

  String? _validateUsername(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter a username';
    }

    if (value.length < 3) {
      return 'Username must be at least 3 characters';
    }

    if (value.length > 20) {
      return 'Username must be less than 20 characters';
    }

    final usernameRegex = RegExp(r'^[a-zA-Z0-9_]+$');
    if (!usernameRegex.hasMatch(value)) {
      return 'Username can only contain letters, numbers and underscore';
    }

    if (_checkingUsername) {
      return 'Checking username availability...';
    }

    if (!_isUsernameAvailable) {
      return 'Username is already taken';
    }

    return null;
  }

  String? _validatePhone(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter a phone number';
    }

    final digitsOnly = value.replaceAll(RegExp(r'\D'), '');

    if (digitsOnly.length < 9) {
      return 'Phone number must be at least 9 digits';
    }
    if (digitsOnly.length > 15) {
      return 'Phone number must be less than 15 digits';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter a password';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters';
    }

    bool hasUppercase = value.contains(RegExp(r'[A-Z]'));
    bool hasDigits = value.contains(RegExp(r'[0-9]'));
    bool hasSpecialCharacters = value.contains(
      RegExp(r'[!@#$%^&*(),.?":{}|<>]'),
    );

    if (!hasUppercase) {
      return 'Include at least one uppercase letter';
    }
    if (!hasDigits) {
      return 'Include at least one number';
    }
    if (!hasSpecialCharacters) {
      return 'Include at least one special character';
    }

    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != _passwordController.text) {
      return 'Passwords do not match';
    }
    return null;
  }

  Future<void> _saveUserToRealtimeDatabase(firebase_auth.User user) async {
    try {
      final fullPhoneNumber =
          '$_selectedCountryCode${_phoneController.text.replaceAll(RegExp(r'\D'), '')}';
      final uniqueEmail = '$fullPhoneNumber@pubgmarketplace.com';

      await _database.child('users').child(user.uid).set({
        'username': _usernameController.text.trim(),
        'phone': fullPhoneNumber,
        'email': uniqueEmail,
        'countryCode': _selectedCountryCode,
        'createdAt': ServerValue.timestamp,
        'updatedAt': ServerValue.timestamp,
        'lastLogin': ServerValue.timestamp,
        'accountType': 'standard',
        'profileCompleted': false,
      });

      await _database.child('phone_numbers').child(fullPhoneNumber).set({
        'userId': user.uid,
        'createdAt': ServerValue.timestamp,
      });

      print('✅ User saved to Firebase Realtime Database');
    } catch (e) {
      print('❌ Error saving to Realtime Database: $e');
      rethrow;
    }
  }

  Future<void> _createSupabaseProfile(firebase_auth.User user) async {
    try {
      final fullPhoneNumber =
          '$_selectedCountryCode${_phoneController.text.replaceAll(RegExp(r'\D'), '')}';
      final uniqueEmail = '$fullPhoneNumber@pubgmarketplace.com';

      print('🔄 Creating Supabase profile for user: ${user.uid}');
      print('📧 Email: $uniqueEmail');
      print('👤 Username: ${_usernameController.text.trim()}');

      // Insert profile into Supabase
      final response = await _supabase.from('profiles').insert({
        'id': user.uid,
        'username': _usernameController.text.trim(),
        'email': uniqueEmail,
        'profile_picture_url': null,
        'status': 'online',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });

      print('✅ Supabase insert completed');

      // Wait a moment for the insert to propagate
      await Future.delayed(const Duration(seconds: 1));

      // Verify the profile was created
      final verifyResponse = await _supabase
          .from('profiles')
          .select()
          .eq('id', user.uid)
          .maybeSingle();

      if (verifyResponse != null) {
        print('🎉 Supabase profile verified: ${verifyResponse['username']}');
      } else {
        print('⚠️ Could not verify Supabase profile creation');
      }
    } catch (e) {
      print('❌ Error creating Supabase profile: $e');

      if (e is PostgrestException) {
        print('🔍 Supabase Error Details:');
        print('   Message: ${e.message}');
        print('   Code: ${e.code}');
        print('   Details: ${e.details}');
        print('   Hint: ${e.hint}');
      }

      // Don't rethrow - allow registration to complete
      print('⚠️ Continuing registration despite Supabase error');
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) {
      _showSnackBar('Please fix the errors in the form', Colors.orange);
      return;
    }

    if (!_acceptTerms) {
      _showSnackBar(
        'Please accept the Terms of Service and Privacy Policy',
        Colors.orange,
      );
      return;
    }

    if (!_isUsernameAvailable) {
      _showSnackBar(
        'Username is already taken. Please choose a different one.',
        Colors.red,
      );
      return;
    }

    if (mounted) {
      setState(() => _isLoading = true);
    }

    firebase_auth.User? user;

    try {
      print('🚀 Starting registration process...');

      final fullPhoneNumber =
          '$_selectedCountryCode${_phoneController.text.replaceAll(RegExp(r'\D'), '')}';
      final uniqueEmail = '$fullPhoneNumber@pubgmarketplace.com';

      // Step 1: Create user in Firebase Auth
      print('📝 Creating Firebase Auth user...');
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: uniqueEmail,
        password: _passwordController.text,
      );

      user = userCredential.user!;
      print('✅ Firebase Auth user created: ${user.uid}');

      // Step 2: Save to Firebase Realtime Database
      print('💾 Saving to Firebase Realtime Database...');
      await _saveUserToRealtimeDatabase(user);

      // Step 3: Create profile in Supabase (with error handling)
      print('🗂️ Creating Supabase profile...');
      try {
        await _createSupabaseProfile(user);
      } catch (e) {
        print(
          '⚠️ Supabase profile creation failed, but continuing registration...',
        );
        // Don't throw - allow registration to complete
      }

      // Step 4: Save user preferences
      print('💿 Saving user preferences...');
      await _saveUserPreferences(user, fullPhoneNumber, uniqueEmail);

      // Step 5: Navigate to home
      print('🎉 Registration completed successfully!');
      _navigateToHome();

      _showSnackBar(
        'Registration successful! Welcome to PUBG Marketplace',
        Colors.green,
      );
    } on firebase_auth.FirebaseAuthException catch (e) {
      // If Firebase Auth failed, clean up any partially created user
      if (user != null) {
        try {
          await user.delete();
          print('🧹 Cleaned up Firebase user due to error');
        } catch (deleteError) {
          print('⚠️ Could not delete user: $deleteError');
        }
      }
      _handleFirebaseError(e);
    } catch (e) {
      // If other errors occurred, clean up
      if (user != null) {
        try {
          await user.delete();
          print('🧹 Cleaned up Firebase user due to error');
        } catch (deleteError) {
          print('⚠️ Could not delete user: $deleteError');
        }
      }
      _handleGenericError(e);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveUserPreferences(
    firebase_auth.User user,
    String phone,
    String email,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('username', _usernameController.text.trim());
      await prefs.setString('phone', phone);
      await prefs.setString('email', email);
      await prefs.setBool('isLoggedIn', true);
      await prefs.setString('userId', user.uid);
      await prefs.setString('countryCode', _selectedCountryCode);
      print('✅ User preferences saved to SharedPreferences');
    } catch (e) {
      print('❌ Error saving to SharedPreferences: $e');
    }
  }

  void _navigateToHome() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) =>
            HomePage(username: _usernameController.text.trim()),
      ),
    );
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.poppins(color: Colors.white)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _handleFirebaseError(firebase_auth.FirebaseAuthException e) {
    String errorMessage = 'Registration failed. Please try again.';

    switch (e.code) {
      case 'email-already-in-use':
        errorMessage =
            'This phone number is already registered. Please try logging in.';
        break;
      case 'weak-password':
        errorMessage =
            'The password is too weak. Please choose a stronger password.';
        break;
      case 'invalid-email':
        errorMessage = 'Invalid email format. Please check your phone number.';
        break;
      case 'operation-not-allowed':
        errorMessage =
            'Email/password accounts are not enabled. Please contact support.';
        break;
      case 'network-request-failed':
        errorMessage = 'Network error. Please check your internet connection.';
        break;
      default:
        errorMessage = 'Registration failed: ${e.message}';
    }

    _showSnackBar(errorMessage, Colors.red);
  }

  void _handleGenericError(dynamic e) {
    print('❌ Unexpected error: $e');
    _showSnackBar(
      'An unexpected error occurred. Please try again.',
      Colors.red,
    );
  }

  Widget _buildCountryCodeDropdown() {
    return Container(
      width: 110,
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white30),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedCountryCode,
          onChanged: (String? newValue) {
            if (newValue != null && mounted) {
              setState(() => _selectedCountryCode = newValue);
            }
          },
          items: _countryCodes
              .map(
                (country) => DropdownMenuItem<String>(
                  value: country['code'],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          country['flag']!,
                          style: const TextStyle(fontSize: 16),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          country['code']!,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
          dropdownColor: Colors.grey[900],
          icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
          isExpanded: true,
        ),
      ),
    );
  }

  Widget _buildPasswordStrengthIndicator() {
    final text = _passwordController.text;
    if (text.isEmpty) return const SizedBox();

    int strength = 0;
    if (text.length >= 6) strength++;
    if (text.contains(RegExp(r'[A-Z]'))) strength++;
    if (text.contains(RegExp(r'[0-9]'))) strength++;
    if (text.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) strength++;

    final Map<int, (String, Color)> strengthMap = {
      1: ('Weak', Colors.red),
      2: ('Fair', Colors.orange),
      3: ('Good', Colors.yellow),
      4: ('Strong', Colors.green),
    };

    final (message, color) = strengthMap[strength] ?? ('', Colors.grey);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text(
          'Password strength: $message',
          style: GoogleFonts.poppins(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: strength / 4,
          backgroundColor: Colors.grey[800],
          color: color,
          minHeight: 4,
          borderRadius: BorderRadius.circular(2),
        ),
      ],
    );
  }

  Widget _buildUsernameAvailabilityIndicator() {
    final text = _usernameController.text;
    if (text.isEmpty || _checkingUsername) return const SizedBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(
              _isUsernameAvailable ? Icons.check_circle : Icons.cancel,
              color: _isUsernameAvailable ? Colors.green : Colors.red,
              size: 16,
            ),
            const SizedBox(width: 4),
            Text(
              _isUsernameAvailable ? 'Username available' : 'Username taken',
              style: GoogleFonts.poppins(
                color: _isUsernameAvailable ? Colors.green : Colors.red,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _showTermsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Terms of Service',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Text(
            'By creating an account, you agree to our Terms of Service and Privacy Policy. '
            'This includes:\n\n'
            '• You are at least 13 years old\n'
            '• You will not use the service for illegal activities\n'
            '• You are responsible for maintaining account security\n'
            '• We may send you service-related communications\n\n'
            'For full terms, please visit our website.',
            style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: GoogleFonts.poppins(color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[900],
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  Text(
                    'PUBG Marketplace',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Create your account',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Username Field
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _usernameController,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Username',
                          labelStyle: GoogleFonts.poppins(
                            color: Colors.white70,
                          ),
                          prefixIcon: const Icon(
                            Icons.person,
                            color: Colors.white70,
                          ),
                          suffixIcon: _checkingUsername
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white70,
                                  ),
                                )
                              : null,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(color: Colors.white30),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: _isUsernameAvailable
                                  ? Colors.blue
                                  : Colors.red,
                            ),
                          ),
                          filled: true,
                          fillColor: Colors.black.withOpacity(0.3),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                        ),
                        validator: _validateUsername,
                      ),
                      _buildUsernameAvailabilityIndicator(),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Phone Number Field
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Phone Number',
                        style: GoogleFonts.poppins(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildCountryCodeDropdown(),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _phoneController,
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 16,
                              ),
                              keyboardType: TextInputType.phone,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(15),
                              ],
                              decoration: InputDecoration(
                                hintText: 'Enter your phone number',
                                hintStyle: GoogleFonts.poppins(
                                  color: Colors.white30,
                                ),
                                prefixIcon: const Icon(
                                  Icons.phone,
                                  color: Colors.white70,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: const BorderSide(
                                    color: Colors.white30,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: const BorderSide(
                                    color: Colors.blue,
                                  ),
                                ),
                                filled: true,
                                fillColor: Colors.black.withOpacity(0.3),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                              ),
                              validator: _validatePhone,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Password Field
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _passwordController,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                        obscureText: _obscurePassword,
                        onChanged: (value) {
                          if (mounted) setState(() {});
                        },
                        decoration: InputDecoration(
                          labelText: 'Password',
                          labelStyle: GoogleFonts.poppins(
                            color: Colors.white70,
                          ),
                          prefixIcon: const Icon(
                            Icons.lock,
                            color: Colors.white70,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                              color: Colors.white70,
                            ),
                            onPressed: () {
                              if (mounted) {
                                setState(
                                  () => _obscurePassword = !_obscurePassword,
                                );
                              }
                            },
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(color: Colors.white30),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(color: Colors.blue),
                          ),
                          filled: true,
                          fillColor: Colors.black.withOpacity(0.3),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                        ),
                        validator: _validatePassword,
                      ),
                      _buildPasswordStrengthIndicator(),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Confirm Password Field
                  TextFormField(
                    controller: _confirmPasswordController,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 16,
                    ),
                    obscureText: _obscureConfirmPassword,
                    decoration: InputDecoration(
                      labelText: 'Confirm Password',
                      labelStyle: GoogleFonts.poppins(color: Colors.white70),
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                        color: Colors.white70,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility
                              : Icons.visibility_off,
                          color: Colors.white70,
                        ),
                        onPressed: () {
                          if (mounted) {
                            setState(
                              () => _obscureConfirmPassword =
                                  !_obscureConfirmPassword,
                            );
                          }
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Colors.white30),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Colors.blue),
                      ),
                      filled: true,
                      fillColor: Colors.black.withOpacity(0.3),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                    ),
                    validator: _validateConfirmPassword,
                  ),
                  const SizedBox(height: 24),

                  // Terms and Conditions
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white30),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: _acceptTerms,
                          onChanged: (value) {
                            if (mounted) {
                              setState(() => _acceptTerms = value ?? false);
                            }
                          },
                          checkColor: Colors.white,
                          fillColor: MaterialStateProperty.resolveWith<Color>((
                            states,
                          ) {
                            return states.contains(MaterialState.selected)
                                ? Colors.blue
                                : Colors.transparent;
                          }),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: _showTermsDialog,
                                child: RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'I agree to the ',
                                        style: GoogleFonts.poppins(
                                          color: Colors.white70,
                                          fontSize: 14,
                                        ),
                                      ),
                                      TextSpan(
                                        text: 'Terms of Service',
                                        style: GoogleFonts.poppins(
                                          color: Colors.blue.shade300,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                      TextSpan(
                                        text: ' and ',
                                        style: GoogleFonts.poppins(
                                          color: Colors.white70,
                                          fontSize: 14,
                                        ),
                                      ),
                                      TextSpan(
                                        text: 'Privacy Policy',
                                        style: GoogleFonts.poppins(
                                          color: Colors.blue.shade300,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'You must accept the terms to create an account',
                                style: GoogleFonts.poppins(
                                  color: Colors.white60,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Register Button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _register,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isLoading ? Colors.grey : Colors.blue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 8,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              'Create Account',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),

                  // Login Redirect
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Already have an account? ',
                        style: GoogleFonts.poppins(color: Colors.white70),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Text(
                          'Sign In',
                          style: GoogleFonts.poppins(
                            color: Colors.blue.shade300,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

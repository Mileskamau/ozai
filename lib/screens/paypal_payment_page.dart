// paypal_payment_page.dart (Backend Integrated Version)
// ignore_for_file: unused_import, unused_field, unused_local_variable, unnecessary_null_comparison, deprecated_member_use, use_build_context_synchronously, avoid_print, dead_code

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:firebase_database/firebase_database.dart';
import 'models/events.dart';
import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'dart:math';

class PaypalPaymentPage extends StatefulWidget {
  final Event event;
  final String? userId; // Make nullable
  final String username;
  final String? selectedTeam;

  const PaypalPaymentPage({
    super.key,
    required this.event,
    required this.userId, // Still required but nullable
    required this.username,
    this.selectedTeam,
  });

  @override
  State<PaypalPaymentPage> createState() => _PaypalPaymentPageState();
}

class _PaypalPaymentPageState extends State<PaypalPaymentPage> {
  final TextEditingController _emailController = TextEditingController();
  bool _isLoading = false;
  bool _isEmailValid = false;
  bool _isProcessing = false;
  String _errorMessage = '';
  String? _paymentId;
  String? _transactionId;
  String? _approvalUrl;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  // Store user ID locally to handle empty/blank case
  late String _userId;

  // Backend Configuration
  static const String _backendBaseUrl =
      'https://mpesa-backend-production-10ca.up.railway.app';

  Timer? _pollingTimer;
  int _pollingAttempts = 0;
  static const int _maxPollingAttempts = 30;

  @override
  void initState() {
    super.initState();

    // Initialize user ID with proper validation
    _userId = _validateAndGetUserId(widget.userId, widget.username);

    _loadUserEmail();
    _emailController.addListener(_validateEmail);

    _debugInfo(); // Debug method
  }

  String _validateAndGetUserId(String? passedUserId, String username) {
    // Check if passed user ID is null, empty, or just whitespace
    if (passedUserId == null || passedUserId.trim().isEmpty) {
      print('⚠️ Passed user ID is invalid: "$passedUserId"');

      // Generate a user ID based on username + timestamp
      final cleanUsername = username.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final random = Random().nextInt(1000000);
      final generatedId = 'user_${cleanUsername}_${timestamp}_$random';

      print('✅ Generated user ID: $generatedId');
      return generatedId;
    }

    // Clean the passed user ID (remove invalid Firebase characters)
    final cleanedId = passedUserId.replaceAll(RegExp(r'[.#$\[\]]'), '_');
    print('✅ Using cleaned user ID: $cleanedId');
    return cleanedId;
  }

  void _debugInfo() {
    print('=== PAYPAL PAYMENT DEBUG ===');
    print('Passed User ID: "${widget.userId}"');
    print('Local User ID: "$_userId"');
    print('User ID length: ${_userId.length}');
    print('Username: ${widget.username}');
    print('Event ID: ${widget.event.id}');
    print('Event Title: ${widget.event.title}');
    print('============================');
  }

  @override
  void dispose() {
    _emailController.dispose();
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadUserEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final savedEmail = prefs.getString('paypal_email') ?? '';

    if (savedEmail.isNotEmpty) {
      setState(() {
        _emailController.text = savedEmail;
      });
    }
  }

  void _validateEmail() {
    final email = _emailController.text.trim();
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    setState(() {
      _isEmailValid = emailRegex.hasMatch(email);
      _errorMessage = _isEmailValid ? '' : 'Please enter a valid email address';
    });
  }

  Future<void> _savePaypalEmail() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('paypal_email', _emailController.text.trim());
  }

  // ================== BACKEND API METHODS ==================

  Future<Map<String, dynamic>?> _createPaypalOrder() async {
    // Validate email first
    if (!_isEmailValid) {
      _showErrorDialog(
        'Email Error',
        'Please enter a valid PayPal email address.',
      );
      return null;
    }

    // Ensure user ID is valid
    if (_userId.isEmpty) {
      // Regenerate if empty
      _userId = _validateAndGetUserId(widget.userId, widget.username);
      print('🔄 Regenerated user ID: $_userId');
    }

    final eventId = widget.event.id.trim();
    if (eventId.isEmpty) {
      _showErrorDialog('Event Error', 'Event ID is missing. Please try again.');
      return null;
    }

    final usdAmount = (widget.event.tournament_amount / 130).toStringAsFixed(2);

    final requestBody = {
      'amount': widget.event.tournament_amount,
      'eventId': eventId,
      'userId': _userId,
      'username': widget.username,
      'email': _emailController.text.trim(),
      'selectedTeam': widget.selectedTeam,
    };

    print('📤 Creating PayPal order with data: $requestBody');

    try {
      final response = await http.post(
        Uri.parse('$_backendBaseUrl/create-paypal-order'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode(requestBody),
      );

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('✅ PayPal order created via backend: ${data['orderId']}');
        print('✅ Approval URL from backend: ${data['approvalUrl']}');
        print('✅ Order links: ${data['links']}');

        // Store payment IDs for polling
        setState(() {
          _paymentId = data['orderId'];
          _transactionId = data['transactionId'];
          _approvalUrl = data['approvalUrl'];
        });

        // Validate approval URL
        if (_approvalUrl == null || _approvalUrl!.isEmpty) {
          print('⚠️ No approval URL in response, checking links...');

          // Try to extract from links array
          if (data['links'] != null && data['links'] is List) {
            final links = List<dynamic>.from(data['links']);
            for (var link in links) {
              if (link['rel'] == 'payer-action' || link['rel'] == 'approve') {
                _approvalUrl = link['href'];
                print('✅ Extracted approval URL from links: $_approvalUrl');
                break;
              }
            }
          }

          // If still no URL, construct one
          if (_approvalUrl == null || _approvalUrl!.isEmpty) {
            if (_paymentId != null) {
              _approvalUrl =
                  'https://www.sandbox.paypal.com/checkoutnow?token=$_paymentId';
              print('✅ Constructed approval URL: $_approvalUrl');
            }
          }
        }

        // Final validation
        if (_approvalUrl == null || _approvalUrl!.isEmpty) {
          throw Exception(
            'No approval URL found in order response. Order ID: ${data['orderId']}',
          );
        }

        // Create pending payment record
        if (data['orderId'] != null && data['transactionId'] != null) {
          await _createPendingPaymentRecord(
            data['transactionId'],
            data['orderId'],
          );
        } else {
          print('⚠️ Warning: Missing orderId or transactionId in response');
        }

        return data;
      } else {
        final errorData = json.decode(response.body);
        print('❌ Failed to create PayPal order: ${response.statusCode}');
        print('Error details: $errorData');

        _showErrorDialog(
          'Payment Error',
          errorData['error'] ??
              'Failed to create payment order. Please try again.',
        );
        return null;
      }
    } catch (e) {
      print('❌ Network error creating PayPal order: $e');
      _showErrorDialog(
        'Network Error',
        'Unable to connect to payment server. Please check your internet connection.',
      );
      return null;
    }
  }

  Future<Map<String, dynamic>?> _capturePaypalPayment(String orderId) async {
    try {
      final response = await http.post(
        Uri.parse('$_backendBaseUrl/capture-paypal-order'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode({'orderId': orderId}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Payment captured via backend: ${data['status']}');
        return data;
      } else {
        print('Failed to capture payment: ${response.statusCode}');
        print('Response: ${response.body}');
        return null;
      }
    } catch (e) {
      print('Error capturing payment: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _getPaymentStatus(String transactionId) async {
    try {
      final response = await http.get(
        Uri.parse('$_backendBaseUrl/payment-status/$transactionId'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        print('Failed to get payment status: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('Error getting payment status: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _getPaypalPaymentStatus(String orderId) async {
    try {
      final response = await http.get(
        Uri.parse('$_backendBaseUrl/paypal-payment-status/$orderId'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        print('Failed to get PayPal payment status: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('Error getting PayPal payment status: $e');
      return null;
    }
  }

  // ================== PAYMENT FLOW ==================

  Future<void> _initiatePaypalPayment() async {
    if (!_isEmailValid) {
      setState(() {
        _errorMessage = 'Please enter a valid PayPal email';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      await _savePaypalEmail();

      // Create PayPal order via backend
      final order = await _createPaypalOrder();

      if (order == null) {
        throw Exception('Failed to create PayPal order');
      }

      // Get approval URL from order response
      final approvalUrl = order['approvalUrl'];

      if (approvalUrl != null && approvalUrl.isNotEmpty) {
        // Open PayPal checkout
        _openPaypalCheckout(approvalUrl);
      } else {
        throw Exception('No approval URL found in order response');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      _showErrorDialog(
        'Payment Error',
        'Failed to initiate PayPal payment: ${e.toString()}',
      );
    }
  }

  void _openPaypalCheckout(String url) {
    setState(() {
      _isLoading = false;
    });

    // Show dialog with instructions
    _showPaypalWebViewDialog(url);
  }

  void _showPaypalWebViewDialog(String url) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[800],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.payment, color: Colors.blue.shade400, size: 30),
            const SizedBox(width: 12),
            Text(
              'Complete PayPal Payment',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Click the button below to open PayPal and complete your payment:',
                style: GoogleFonts.poppins(color: Colors.white70),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.withOpacity(0.3)),
                ),
                child: Column(
                  children: [
                    Text(
                      'Amount: \$${(widget.event.tournament_amount / 130).toStringAsFixed(2)} USD',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Event: ${widget.event.title}',
                      style: GoogleFonts.poppins(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  // Launch PayPal URL
                  _launchPaypalUrl(url);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade600,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.payment, size: 24),
                    const SizedBox(width: 12),
                    Text(
                      'Open PayPal',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.orange.shade400,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Important',
                          style: GoogleFonts.poppins(
                            color: Colors.orange.shade400,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '1. Complete payment on PayPal\n'
                      '2. Wait for confirmation page\n'
                      '3. Return to this app\n'
                      '4. Click "I Have Paid" below \n'
                      '5. Please have a paypal account ready',
                      style: GoogleFonts.poppins(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context, false);
            },
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _startPaymentPolling();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade600,
              foregroundColor: Colors.white,
            ),
            child: Text(
              'I Have Paid',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _launchPaypalUrl(String url) async {
    try {
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Cannot open PayPal. Please copy the URL manually.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      print('Error launching URL: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error opening PayPal: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _startPaymentPolling() {
    if (_paymentId == null) return;

    setState(() {
      _isProcessing = true;
      _pollingAttempts = 0;
    });

    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      if (_pollingAttempts >= _maxPollingAttempts) {
        _stopPolling();
        _showTimeoutDialog();
        return;
      }

      _pollingAttempts++;
      await _checkPaymentStatus();
    });
  }

  Future<void> _checkPaymentStatus() async {
    if (_paymentId == null) return;

    try {
      // Use PayPal-specific endpoint for better status checking
      final paymentStatus = await _getPaypalPaymentStatus(_paymentId!);

      if (paymentStatus != null) {
        final status = paymentStatus['status'];
        final success = paymentStatus['success'] == true;

        if (status == 'completed' || success) {
          // Payment is completed, capture it if needed
          await _capturePaypalPayment(_paymentId!);

          _stopPolling();
          await _completePayment();
          _showSuccessDialog();
        } else if (status == 'failed' || status == 'cancelled') {
          _stopPolling();
          _showErrorDialog(
            'Payment Failed',
            'PayPal payment was cancelled or failed. Please try again.',
          );
        }
        // Continue polling for other statuses (pending, created, approved)
      } else {
        // Fallback to general payment status endpoint
        await _checkGeneralPaymentStatus();
      }
    } catch (e) {
      print('Error checking PayPal payment status: $e');
      // Fallback to general payment status endpoint
      await _checkGeneralPaymentStatus();
    }
  }

  Future<void> _checkGeneralPaymentStatus() async {
    if (_transactionId == null) return;

    try {
      final paymentStatus = await _getPaymentStatus(_transactionId!);

      if (paymentStatus != null) {
        final status = paymentStatus['status'];
        final success = paymentStatus['success'] == true;

        if (status == 'completed' || success) {
          _stopPolling();
          await _completePayment();
          _showSuccessDialog();
        } else if (status == 'failed') {
          _stopPolling();
          _showErrorDialog(
            'Payment Failed',
            paymentStatus['message'] ?? 'Payment failed. Please try again.',
          );
        }
      }
    } catch (e) {
      print('Error checking general payment status: $e');
    }
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    setState(() {
      _isProcessing = false;
    });
  }

  Future<void> _createPendingPaymentRecord(
    String transactionId,
    String paypalOrderId,
  ) async {
    try {
      // Validate and sanitize all inputs
      final userId = _userId;
      final eventId = widget.event.id.trim();

      if (eventId.isEmpty) {
        print('❌ Event ID is empty');
        throw Exception('Event ID is empty');
      }

      // Double-check user ID
      if (userId.isEmpty) {
        print('❌ User ID is empty after validation');
        // Generate emergency user ID
        final emergencyId =
            'emergency_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(10000)}';
        _userId = emergencyId;
        print('✅ Generated emergency user ID: $emergencyId');
      }

      // Clean the IDs for Firebase
      final safeEventId = eventId.replaceAll(RegExp(r'[.#$\[\]]'), '_');
      final safeUserId = _userId.replaceAll(RegExp(r'[.#$\[\]]'), '_');

      // Ensure safe IDs are not empty
      if (safeEventId.isEmpty) {
        throw Exception('Safe event ID is empty after cleaning');
      }
      if (safeUserId.isEmpty) {
        throw Exception('Safe user ID is empty after cleaning');
      }

      print(
        'Creating payment record for event: "$safeEventId", user: "$safeUserId"',
      );

      // Create event participants record
      final participantData = {
        'userId': _userId,
        'username': widget.username,
        'eventId': eventId,
        'selectedTeam': widget.selectedTeam,
        'paymentStatus': 'pending',
        'paymentMethod': 'paypal',
        'transactionId': transactionId,
        'paypalOrderId': paypalOrderId,
        'amount': widget.event.tournament_amount,
        'paypalEmail': _emailController.text.trim(),
        'joinedAt': ServerValue.timestamp,
        'status': 'payment_pending',
        'createdAt': ServerValue.timestamp,
        'isGeneratedId':
            _userId != widget.userId?.trim(), // Mark if we generated the ID
      };

      print('Participant data to save: $participantData');

      await _database
          .child('event_participants')
          .child(safeEventId)
          .child(safeUserId)
          .set(participantData);

      print('✅ Event participant record created');

      // Create separate PayPal payments record
      final paymentData = {
        'eventId': eventId,
        'safeEventId': safeEventId,
        'userId': _userId,
        'safeUserId': safeUserId,
        'username': widget.username,
        'amount': widget.event.tournament_amount,
        'amountUSD': (widget.event.tournament_amount / 130).toStringAsFixed(2),
        'transactionId': transactionId,
        'paypalOrderId': paypalOrderId,
        'paypalEmail': _emailController.text.trim(),
        'status': 'pending',
        'timestamp': ServerValue.timestamp,
        'selectedTeam': widget.selectedTeam,
        'createdAt': ServerValue.timestamp,
        'isGeneratedId': _userId != widget.userId?.trim(),
      };

      print('Payment data to save: $paymentData');

      await _database
          .child('paypal_payments')
          .child(transactionId)
          .set(paymentData);

      print('✅ PayPal payment record created successfully');
    } catch (e) {
      print('❌ Error in createPendingPaymentRecord: $e');
      print('Stack trace: ${e.toString()}');

      // Always create a backup record in a safe location
      try {
        final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
        final safePath =
            'payment_backups/${timestamp}_${Random().nextInt(1000)}';

        await _database.child(safePath).set({
          'eventId': widget.event.id,
          'userId': _userId,
          'originalUserId': widget.userId ?? 'empty',
          'transactionId': transactionId,
          'paypalOrderId': paypalOrderId,
          'error': e.toString(),
          'timestamp': ServerValue.timestamp,
          'email': _emailController.text.trim(),
        });

        print('✅ Created backup payment record at path: $safePath');
      } catch (backupError) {
        print('❌ Backup also failed: $backupError');
      }
    }
  }

  Future<void> _completePayment() async {
    try {
      // Use local userId
      final userId = _userId;
      final eventId = widget.event.id;

      if (eventId == null || eventId.isEmpty) {
        print('⚠️ Event ID is empty during completion');
        return;
      }

      // Clean the IDs for Firebase
      final safeEventId = eventId.replaceAll(RegExp(r'[.#$\[\]]'), '_');
      final safeUserId = userId.replaceAll(RegExp(r'[.#$\[\]]'), '_');

      print('Completing payment for event: $safeEventId, user: $safeUserId');

      // Update payment status in event_participants
      await _database
          .child('event_participants')
          .child(safeEventId)
          .child(safeUserId)
          .update({
            'paymentStatus': 'completed',
            'status': 'paid_pending_team',
            'paymentCompletedAt': ServerValue.timestamp,
            'updatedAt': ServerValue.timestamp,
          });

      // Update PayPal payments record if we have transactionId
      if (_transactionId != null) {
        await _database.child('paypal_payments').child(_transactionId!).update({
          'status': 'completed',
          'completedAt': ServerValue.timestamp,
          'paypalOrderId': _paymentId,
          'updatedAt': ServerValue.timestamp,
        });
      }

      print('✅ Payment completed successfully in Firebase');

      // Add user to team if selected
      if (widget.selectedTeam != null) {
        await _addUserToTeam();
      }
    } catch (e) {
      print('❌ Error completing payment: $e');

      // Try alternative completion method
      try {
        if (_transactionId != null) {
          await _database
              .child('completed_payments')
              .child(_transactionId!)
              .set({
                'eventId': widget.event.id,
                'userId': _userId,
                'orderId': _paymentId,
                'completedAt': ServerValue.timestamp,
                'error': 'Main completion failed: $e',
              });
          print('✅ Created alternative completion record');
        }
      } catch (fallbackError) {
        print('❌ Alternative completion also failed: $fallbackError');
      }
    }
  }

  Future<void> _addUserToTeam() async {
    if (widget.selectedTeam == null) return;

    try {
      // Use local userId
      final userId = _userId;
      final eventId = widget.event.id;

      if (eventId == null || eventId.isEmpty) {
        print('⚠️ Event ID is empty for team addition');
        return;
      }

      // Clean the event ID
      final safeEventId = eventId.replaceAll(RegExp(r'[.#$\[\]]'), '_');
      final safeUserId = userId.replaceAll(RegExp(r'[.#$\[\]]'), '_');

      final teamKey = 'team_${widget.selectedTeam!.toString().padLeft(2, '0')}';
      final teamRef = _database
          .child('event_teams')
          .child(safeEventId)
          .child(teamKey);

      // Get current team members
      final teamSnapshot = await teamRef.get();
      List<dynamic> members = [];

      if (teamSnapshot.exists) {
        final teamData = Map<String, dynamic>.from(
          teamSnapshot.value as Map<dynamic, dynamic>,
        );
        members = teamData['members'] ?? [];

        // If this is the first member, they become captain
        if (members.isEmpty) {
          await _database
              .child('event_participants')
              .child(safeEventId)
              .child(safeUserId)
              .update({'isCaptain': true});
        }
      }

      // Add user to team
      members.add({
        'userId': userId,
        'safeUserId': safeUserId,
        'username': widget.username,
        'joinedAt': ServerValue.timestamp,
        'paymentMethod': 'paypal',
      });

      await teamRef.update({
        'members': members,
        'teamNumber': widget.selectedTeam,
        'eventId': eventId,
        'safeEventId': safeEventId,
        'lastUpdated': ServerValue.timestamp,
        'teamSize': members.length,
      });

      // Update participant status
      await _database
          .child('event_participants')
          .child(safeEventId)
          .child(safeUserId)
          .update({
            'status': 'joined',
            'teamNumber': widget.selectedTeam,
            'teamJoinedAt': ServerValue.timestamp,
          });

      // Update event participant count
      final currentCount = widget.event.currentParticipants;
      await _database.child('events').child(safeEventId).update({
        'currentParticipants': currentCount + 1,
        'lastUpdated': ServerValue.timestamp,
      });

      print('✅ User added to team ${widget.selectedTeam}');
    } catch (e) {
      print('❌ Error adding user to team: $e');

      // Fallback team addition
      try {
        final fallbackRef = _database.child('team_fallbacks').push();
        await fallbackRef.set({
          'eventId': widget.event.id,
          'userId': _userId,
          'team': widget.selectedTeam,
          'username': widget.username,
          'error': e.toString(),
          'timestamp': ServerValue.timestamp,
        });
        print('✅ Created team fallback record');
      } catch (fallbackError) {
        print('❌ Team fallback also failed: $fallbackError');
      }
    }
  }

  void _showTimeoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[800],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.timer_off, color: Colors.orange.shade400, size: 30),
            const SizedBox(width: 12),
            Text(
              'Payment Timeout',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'We did not receive payment confirmation within the expected time.',
              style: GoogleFonts.poppins(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            Text(
              'Please check your PayPal account or try again.',
              style: GoogleFonts.poppins(
                color: Colors.orange.shade400,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'What to do:',
                    style: GoogleFonts.poppins(
                      color: Colors.orange.shade400,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '1. Check your PayPal account\n'
                    '2. Look for the transaction\n'
                    '3. Contact support if needed\n'
                    '4. Try the payment again',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: GoogleFonts.poppins(
                color: Colors.orange.shade400,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _startPaymentPolling(); // Retry polling
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade600,
              foregroundColor: Colors.white,
            ),
            child: Text(
              'Retry',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green.shade400, size: 30),
            const SizedBox(width: 12),
            Text(
              'Payment Successful! 🎉',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.green.withOpacity(0.2),
                    Colors.blue.withOpacity(0.2),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.event, color: Colors.white70),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Event',
                              style: GoogleFonts.poppins(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              widget.event.title,
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.payments, color: Colors.white70),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Amount Paid',
                              style: GoogleFonts.poppins(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              '\$${(widget.event.tournament_amount / 130).toStringAsFixed(2)} USD',
                              style: GoogleFonts.poppins(
                                color: Colors.green.shade400,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (widget.selectedTeam != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(Icons.groups, color: Colors.white70),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Team',
                                style: GoogleFonts.poppins(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                'Team ${widget.selectedTeam}',
                                style: GoogleFonts.poppins(
                                  color: Colors.blue.shade400,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.group_add, color: Colors.orange.shade400),
                      const SizedBox(width: 8),
                      Text(
                        'Payment Confirmed!',
                        style: GoogleFonts.poppins(
                          color: Colors.orange.shade400,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Your PayPal payment has been verified successfully.',
                    style: GoogleFonts.poppins(color: Colors.white70),
                  ),
                  const SizedBox(height: 8),
                  if (widget.selectedTeam != null)
                    Text(
                      'You have been added to Team ${widget.selectedTeam}.',
                      style: GoogleFonts.poppins(
                        color: Colors.blue.shade400,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // Close success dialog
              Navigator.pop(context, true); // Return success
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade600,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Continue',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[800],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red.shade400, size: 30),
            const SizedBox(width: 12),
            Text(
              title,
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message, style: GoogleFonts.poppins(color: Colors.white70)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '💡 Tips:',
                    style: GoogleFonts.poppins(
                      color: Colors.orange.shade400,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '• Ensure your PayPal account has sufficient balance\n'
                    '• Check if PayPal is available in your region\n'
                    '• Verify your email address is correct\n'
                    '• Try using a different payment method',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'OK',
              style: GoogleFonts.poppins(
                color: Colors.blue.shade400,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _initiatePaypalPayment(); // Retry payment
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade600,
              foregroundColor: Colors.white,
            ),
            child: Text(
              'Retry',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _cancelPayment() {
    _stopPolling();
    Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[900],
      appBar: AppBar(
        backgroundColor: Colors.grey[900],
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: _cancelPayment,
        ),
        title: Text(
          'PayPal Payment',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _isLoading
          ? _buildLoadingState()
          : _isProcessing
          ? _buildProcessingState()
          : _buildPaymentForm(),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Colors.blue, strokeWidth: 3),
          const SizedBox(height: 20),
          Text(
            'Creating PayPal Order...',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Contacting payment server',
            style: GoogleFonts.poppins(color: Colors.white54, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 60,
            height: 60,
            child: CircularProgressIndicator(
              strokeWidth: 4,
              color: Colors.blue.shade400,
              backgroundColor: Colors.blue.withOpacity(0.2),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Verifying Payment...',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Checking PayPal payment status',
            style: GoogleFonts.poppins(color: Colors.white70),
          ),
          const SizedBox(height: 16),
          Text(
            'Attempt $_pollingAttempts/$_maxPollingAttempts',
            style: GoogleFonts.poppins(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 20),
          Container(
            width: 200,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[800],
              borderRadius: BorderRadius.circular(2),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: _pollingAttempts / _maxPollingAttempts,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blue.shade400, Colors.blue.shade600],
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentForm() {
    final usdAmount = (widget.event.tournament_amount / 130).toStringAsFixed(2);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Event Summary
          _buildEventSummary(),
          const SizedBox(height: 32),

          // Amount Display
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade800, Colors.blue.shade600],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  'Amount to Pay',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '\$$usdAmount',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      'USD',
                      style: GoogleFonts.poppins(
                        color: Colors.white70,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '≈ KSh ${widget.event.tournament_amount.toInt()} KES',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Exchange Rate: 1 USD ≈ 130 KES',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // PayPal Email Input
          Text(
            'PayPal Email',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Enter your PayPal registered email address',
            style: GoogleFonts.poppins(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            style: GoogleFonts.poppins(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'e.g., user@example.com',
              hintStyle: GoogleFonts.poppins(color: Colors.white54),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.blue.shade400, width: 2),
              ),
              prefixIcon: Icon(Icons.email, color: Colors.blue.shade400),
              suffixIcon: _emailController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear, color: Colors.white54),
                      onPressed: () {
                        _emailController.clear();
                        _validateEmail();
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
          if (_errorMessage.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.error_outline, color: Colors.red.shade400, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorMessage,
                    style: GoogleFonts.poppins(
                      color: Colors.red.shade400,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 32),

          // PayPal Benefits
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bolt, color: Colors.blue.shade400),
                    const SizedBox(width: 8),
                    Text(
                      'Fast & Secure Checkout',
                      style: GoogleFonts.poppins(
                        color: Colors.blue.shade400,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '• Complete payment in just 2 clicks\n'
                  '• No need to enter card details\n'
                  '• Instant payment verification\n'
                  '• Secure PayPal encryption\n'
                  '• International payments supported',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _cancelPayment,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withOpacity(0.3)),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: _isEmailValid ? _initiatePaypalPayment : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isEmailValid
                        ? Colors.blue.shade600
                        : Colors.grey[700],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.payment, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Pay with PayPal',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Security Note
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.security, color: Colors.green.shade400, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Secure payment powered by PayPal. Your financial information is never stored on our servers.',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventSummary() {
    final DateTime eventDate = DateTime.parse(widget.event.date);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[800],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Event Summary',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Event Image
              if (widget.event.thumbnail.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    widget.event.thumbnail,
                    width: 50,
                    height: 50,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.grey[700],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.emoji_events,
                          color: Colors.grey[500],
                        ),
                      );
                    },
                  ),
                )
              else
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.grey[700],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.emoji_events, color: Colors.grey[500]),
                ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.event.title,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          color: Colors.white54,
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${eventDate.day}/${eventDate.month}/${eventDate.year}',
                          style: GoogleFonts.poppins(
                            color: Colors.white54,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Icon(Icons.people, color: Colors.white54, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          '${widget.event.currentParticipants}/${widget.event.maxParticipants}',
                          style: GoogleFonts.poppins(
                            color: Colors.white54,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    if (widget.selectedTeam != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.groups,
                            color: Colors.blue.shade400,
                            size: 12,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Team ${widget.selectedTeam}',
                            style: GoogleFonts.poppins(
                              color: Colors.blue.shade400,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

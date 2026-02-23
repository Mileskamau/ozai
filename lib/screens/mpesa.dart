// mpesa.dart - COMPLETE FIXED VERSION
// ignore_for_file: unused_import, unused_field, avoid_print, deprecated_member_use

import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ozai/screens/models/events.dart';
import 'package:ozai/screens/team_manager.dart';

class MpesaPaymentPage extends StatefulWidget {
  final Event event;
  final String userId;
  final String username;
  final String? selectedTeam;

  const MpesaPaymentPage({
    super.key,
    required this.event,
    required this.userId,
    required this.username,
    this.selectedTeam,
  });

  @override
  State<MpesaPaymentPage> createState() => _MpesaPaymentPageState();
}

class _MpesaPaymentPageState extends State<MpesaPaymentPage> {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  final TextEditingController _phoneController = TextEditingController();
  final TeamManager _teamManager = TeamManager();

  bool _isProcessing = false;
  bool _paymentInitiated = false;
  bool _paymentCompleted = false;
  bool _hasExistingRegistration = false;
  String _transactionId = '';
  String _paymentStatus = 'pending';
  String? _errorMessage;
  Map<String, dynamic>? _existingRegistrationData;

  // Payment polling variables
  int _pollingAttempts = 0;
  final int _maxPollingAttempts = 30;
  Timer? _pollingTimer;

  // Backend API URL
  final String _backendUrl =
      'https://mpesa-backend-production-10ca.up.railway.app';

  @override
  void initState() {
    super.initState();
    _phoneController.text = '2547';
    _checkExistingRegistration();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _stopPolling();
    super.dispose();
  }

  // Check if user already has a registration for this event
  Future<void> _checkExistingRegistration() async {
    try {
      final snapshot = await _database
          .child('event_participants')
          .child(widget.event.id)
          .child(widget.userId)
          .get();

      if (snapshot.exists) {
        final data = Map<String, dynamic>.from(
          snapshot.value as Map<dynamic, dynamic>,
        );
        setState(() {
          _existingRegistrationData = data;
          _hasExistingRegistration = true;
        });

        final paymentStatus = data['paymentStatus'] ?? 'pending';
        final status = data['status'] ?? 'pending';

        print('📋 Existing registration found:');
        print('Payment Status: $paymentStatus');
        print('Status: $status');

        // Handle based on payment status
        if (paymentStatus == 'completed' ||
            status.contains('confirmed') ||
            status.contains('paid')) {
          // User already paid and joined
          _showAlreadyRegisteredDialog(data);
        } else if (paymentStatus == 'pending' ||
            paymentStatus == 'processing') {
          // User has pending payment
          _handlePendingPayment(data);
        } else if (paymentStatus == 'failed' || paymentStatus == 'cancelled') {
          // User had a failed/cancelled payment - allow retry
          print('ℹ️ Previous payment was $paymentStatus - allowing retry');
        }
      }
    } catch (e) {
      print('❌ Error checking existing registration: $e');
    }
  }

  void _showAlreadyRegisteredDialog(Map<String, dynamic> data) {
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
              'Already Registered! ✅',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withOpacity(0.3)),
              ),
              child: Column(
                children: [
                  Text(
                    'You are already registered for',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.event.title,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.group, color: Colors.blue.shade400, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Your Squad',
                        style: GoogleFonts.poppins(
                          color: Colors.blue.shade400,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    data['teamName'] ?? 'Your Team',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Team Code: ${data['teamCode'] ?? 'N/A'}',
                    style: GoogleFonts.poppins(
                      color: Colors.orange.shade400,
                      fontSize: 14,
                    ),
                  ),
                  if (data['position'] == 1) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.orange.withOpacity(0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.star,
                            color: Colors.orange.shade400,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Team Captain',
                            style: GoogleFonts.poppins(
                              color: Colors.orange.shade400,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pop(context, true); // Return to home with success
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            ),
            child: Text(
              'Back to Events',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _handlePendingPayment(Map<String, dynamic> data) {
    final transactionId = data['transactionId'] ?? data['paymentId'];
    if (transactionId != null && transactionId.toString().isNotEmpty) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.grey[900],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(
                Icons.pending_actions,
                color: Colors.orange.shade400,
                size: 30,
              ),
              const SizedBox(width: 12),
              Text(
                'Pending Payment Found ⏳',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'You have an incomplete payment for this event.',
                style: GoogleFonts.poppins(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: Column(
                  children: [
                    Text(
                      'Transaction ID:',
                      style: GoogleFonts.poppins(
                        color: Colors.orange.shade400,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      transactionId.toString(),
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 10,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Status: ${data['paymentStatus'] ?? 'pending'}',
                      style: GoogleFonts.poppins(
                        color: Colors.orange.shade400,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'What would you like to do?',
                style: GoogleFonts.poppins(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                // Cancel the pending payment and start fresh
                _cancelPendingPayment(transactionId.toString(), data);
              },
              child: Text(
                'Cancel & Start Fresh',
                style: GoogleFonts.poppins(color: Colors.red.shade400),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                // Resume payment polling
                setState(() {
                  _paymentInitiated = true;
                  _transactionId = transactionId.toString();
                });
                _startPolling(transactionId.toString());
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade600,
                foregroundColor: Colors.white,
              ),
              child: Text(
                'Resume Payment',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _cancelPendingPayment(
    String transactionId,
    Map<String, dynamic> data,
  ) async {
    try {
      await _updatePaymentStatus(
        transactionId,
        'cancelled',
        'User cancelled pending payment',
      );

      // Also remove from event_participants if it exists
      await _database
          .child('event_participants')
          .child(widget.event.id)
          .child(widget.userId)
          .update({
            'status': 'cancelled',
            'paymentStatus': 'cancelled',
            'cancelledAt': DateTime.now().toIso8601String(),
          });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cancelled pending payment. You can now start fresh.'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      print('❌ Error cancelling pending payment: $e');
    }
  }

  // Initiate payment through your backend
  Future<Map<String, dynamic>?> _initiateMpesaPayment(
    String phoneNumber,
    double amount,
  ) async {
    try {
      print('📱 Initiating M-Pesa payment to backend...');

      final response = await http.post(
        Uri.parse('$_backendUrl/initiate-payment'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phone': phoneNumber,
          'amount': amount,
          'accountReference': 'PUBG-${widget.event.id}',
          'eventId': widget.event.id,
          'userId': widget.userId,
        }),
      );

      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        if (data['success'] == true || data['ResponseCode'] == '0') {
          final transactionId =
              data['transactionId'] ?? data['CheckoutRequestID'];

          // Create PENDING payment record (not completed)
          await _createPendingPaymentRecord(transactionId, amount, phoneNumber);

          return {
            'success': true,
            'transactionId': transactionId,
            'message':
                data['ResponseDescription'] ?? 'Payment initiated successfully',
          };
        } else {
          return {
            'success': false,
            'message':
                data['error'] ??
                data['ResponseDescription'] ??
                'Payment initiation failed',
          };
        }
      } else {
        return {
          'success': false,
          'message': 'Server error: ${response.statusCode}',
        };
      }
    } catch (e) {
      print('❌ Error initiating payment: $e');
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  // Create PENDING payment record (not completed)
  Future<void> _createPendingPaymentRecord(
    String transactionId,
    double amount,
    String phoneNumber,
  ) async {
    try {
      final participantData = {
        'userId': widget.userId,
        'username': widget.username,
        'eventId': widget.event.id,
        'selectedTeam': widget.selectedTeam,
        'paymentStatus': 'pending',
        'paymentMethod': 'mpesa',
        'transactionId': transactionId,
        'paymentId': transactionId,
        'amount': amount,
        'entryFee': amount,
        'phoneNumber': phoneNumber,
        'status': 'payment_pending',
        'joinedAt': DateTime.now().toIso8601String(),
        'createdAt': DateTime.now().toIso8601String(),
      };

      await _database
          .child('event_participants')
          .child(widget.event.id)
          .child(widget.userId)
          .set(participantData);

      // Create separate M-Pesa payment record
      final paymentData = {
        'eventId': widget.event.id,
        'userId': widget.userId,
        'username': widget.username,
        'amount': amount,
        'phoneNumber': phoneNumber,
        'transactionId': transactionId,
        'status': 'pending',
        'selectedTeam': widget.selectedTeam,
        'createdAt': DateTime.now().toIso8601String(),
      };

      await _database
          .child('mpesa_payments')
          .child(transactionId)
          .set(paymentData);

      print('✅ Created PENDING payment record for transaction: $transactionId');
    } catch (e) {
      print('❌ Error creating pending payment record: $e');
    }
  }

  // Check payment status from backend
  Future<Map<String, dynamic>?> _checkPaymentStatus(
    String transactionId,
  ) async {
    try {
      print('🔍 Checking payment status for: $transactionId');

      final response = await http.get(
        Uri.parse('$_backendUrl/payment-status/$transactionId'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return data;
      } else {
        return {'success': false, 'message': 'Failed to check payment status'};
      }
    } catch (e) {
      print('❌ Error checking payment status: $e');
      return null;
    }
  }

  void _startPolling(String transactionId) {
    _stopPolling();
    _pollingAttempts = 0;

    _pollingTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (_pollingAttempts >= _maxPollingAttempts) {
        _stopPolling();
        await _handlePaymentTimeout(transactionId);
        return;
      }

      _pollingAttempts++;

      // Update UI
      if (mounted) {
        setState(() {
          _paymentStatus = 'polling_$_pollingAttempts';
        });
      }

      final statusResult = await _checkPaymentStatus(transactionId);

      if (statusResult != null) {
        final success = statusResult['success'] == true;
        final status = statusResult['status']?.toString().toLowerCase();

        if (success || status == 'completed' || status == 'success') {
          // Payment completed successfully
          _stopPolling();
          await _handlePaymentSuccess(transactionId);
          return;
        } else if (status == 'failed' || status == 'cancelled') {
          // Payment failed or cancelled
          _stopPolling();
          await _handlePaymentFailure(
            transactionId,
            statusResult['message'] ?? 'Payment failed',
          );
          return;
        }
      }

      // Continue polling for other statuses (pending, processing)
    });
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> _handlePaymentSuccess(String transactionId) async {
    print('✅ Payment completed successfully');

    // Update payment status to completed
    await _updatePaymentStatus(
      transactionId,
      'completed',
      'Payment completed successfully',
    );

    // Complete team joining
    await _completeTeamJoining();
  }

  Future<void> _handlePaymentFailure(
    String transactionId,
    String message,
  ) async {
    print('❌ Payment failed: $message');

    await _updatePaymentStatus(transactionId, 'failed', message);

    if (mounted) {
      setState(() {
        _isProcessing = false;
        _paymentInitiated = false;
        _errorMessage = message;
      });

      _showError(message);
    }
  }

  Future<void> _handlePaymentTimeout(String transactionId) async {
    print('⏰ Payment timeout');

    await _updatePaymentStatus(
      transactionId,
      'timeout',
      'Payment polling timeout',
    );

    if (mounted) {
      _showError('Payment timeout. Please check your phone and try again.');
      setState(() {
        _isProcessing = false;
        _paymentInitiated = false;
      });
    }
  }

  Future<void> _updatePaymentStatus(
    String transactionId,
    String status,
    String message,
  ) async {
    try {
      // Update event_participants
      await _database
          .child('event_participants')
          .child(widget.event.id)
          .child(widget.userId)
          .update({
            'paymentStatus': status,
            'status': status == 'completed' ? 'confirmed' : 'payment_$status',
            'paymentMessage': message,
            'updatedAt': DateTime.now().toIso8601String(),
          });

      // Update mpesa_payments
      final paymentRef = _database
          .child('mpesa_payments')
          .orderByChild('transactionId')
          .equalTo(transactionId);

      final snapshot = await paymentRef.get();
      if (snapshot.exists) {
        final data = Map<String, dynamic>.from(
          snapshot.value as Map<dynamic, dynamic>,
        );
        final paymentKey = data.keys.first;
        await _database.child('mpesa_payments').child(paymentKey).update({
          'status': status,
          'message': message,
          'updatedAt': DateTime.now().toIso8601String(),
        });
      }

      print('✅ Updated payment status to: $status');
    } catch (e) {
      print('❌ Error updating payment status: $e');
    }
  }

  Future<void> _processPayment() async {
    if (_phoneController.text.isEmpty || _phoneController.text.length < 12) {
      _showError('Please enter a valid phone number (e.g., 254712345678)');
      return;
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      await _realMpesaPayment();
    } catch (e) {
      _showError('Payment failed: $e');
      setState(() {
        _isProcessing = false;
      });
    }
  }

  Future<void> _realMpesaPayment() async {
    final phoneNumber = _phoneController.text;
    final amount = widget.event.tournament_amount;

    final result = await _initiateMpesaPayment(phoneNumber, amount);

    if (result != null && result['success'] == true) {
      setState(() {
        _paymentInitiated = true;
        _transactionId = result['transactionId'];
      });

      _showSuccessDialog('Payment initiated! Check your phone for STK Push.');

      // Start polling for payment status
      _startPolling(_transactionId);
    } else {
      _showError(result?['message'] ?? 'Failed to initiate payment');
      setState(() {
        _isProcessing = false;
      });
    }
  }

  Future<void> _completeTeamJoining() async {
    if (widget.selectedTeam == null) {
      _showError('No team selected. Please try again.');
      setState(() {
        _isProcessing = false;
        _paymentInitiated = false;
      });
      return;
    }

    try {
      final result = await _teamManager.joinTeam(
        eventId: widget.event.id,
        teamId: widget.selectedTeam!,
        userId: widget.userId,
        username: widget.username,
        paymentId: _transactionId,
        entryFee: widget.event.tournament_amount,
      );

      if (result['success'] == true) {
        setState(() {
          _paymentCompleted = true;
          _paymentStatus = 'completed';
          _isProcessing = false;
        });

        // Show success dialog
        _showPaymentSuccessDialog(result);
      } else {
        _showError(
          'Payment succeeded but failed to join team: ${result['error']}',
        );
        setState(() {
          _isProcessing = false;
          _paymentInitiated = false;
        });
      }
    } catch (e) {
      _showError('Error completing team joining: $e');
      setState(() {
        _isProcessing = false;
        _paymentInitiated = false;
      });
    }
  }

  void _showPaymentSuccessDialog(Map<String, dynamic> result) {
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
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withOpacity(0.3)),
              ),
              child: Column(
                children: [
                  Text(
                    'You have joined',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.event.title,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.group, color: Colors.blue.shade400, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Your Squad',
                        style: GoogleFonts.poppins(
                          color: Colors.blue.shade400,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    result['teamName'] ?? 'Your Team',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Team Code: ${result['teamCode'] ?? 'N/A'}',
                    style: GoogleFonts.poppins(
                      color: Colors.orange.shade400,
                      fontSize: 14,
                    ),
                  ),
                  if (result['isCaptain'] == true) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.orange.withOpacity(0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.star,
                            color: Colors.orange.shade400,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Team Captain',
                            style: GoogleFonts.poppins(
                              color: Colors.orange.shade400,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.receipt, color: Colors.white70, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        'Transaction ID',
                        style: GoogleFonts.poppins(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _transactionId,
                    style: GoogleFonts.poppins(
                      color: Colors.green.shade400,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pop(context, true); // Return to home with success
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            ),
            child: Text(
              'Awesome! Back to Events',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _showError(String message) {
    setState(() {
      _errorMessage = message;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.error, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: GoogleFonts.poppins())),
          ],
        ),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showSuccessDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.info, color: Colors.blue.shade400),
            const SizedBox(width: 12),
            Text(
              'Payment Initiated',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: GoogleFonts.poppins(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'OK',
              style: GoogleFonts.poppins(color: Colors.orange.shade400),
            ),
          ),
        ],
      ),
    );
  }

  void _cancelPayment() {
    if (_paymentInitiated || _isProcessing) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.grey[900],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(Icons.warning, color: Colors.orange.shade400),
              const SizedBox(width: 12),
              Text(
                'Cancel Payment? ⚠️',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Text(
            'Are you sure you want to cancel this payment? '
            'This will mark the payment as cancelled and you can try again later.',
            style: GoogleFonts.poppins(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Continue Payment',
                style: GoogleFonts.poppins(color: Colors.blue.shade400),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _handleManualCancellation();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
              ),
              child: Text(
                'Cancel Payment',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    } else {
      Navigator.pop(context, false);
    }
  }

  void _handleManualCancellation() async {
    if (_transactionId.isNotEmpty) {
      await _updatePaymentStatus(
        _transactionId,
        'cancelled',
        'User manually cancelled payment',
      );
    }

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
          'M-Pesa Payment',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _paymentCompleted
          ? _buildPaymentSuccess()
          : _paymentInitiated
          ? _buildPaymentProcessing()
          : _buildPaymentForm(),
    );
  }

  Widget _buildPaymentForm() {
    final amount = widget.event.tournament_amount;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Event Summary
          Container(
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
                        child: Icon(
                          Icons.emoji_events,
                          color: Colors.grey[500],
                        ),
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
                          if (widget.selectedTeam != null) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Selected Team: ${widget.selectedTeam}',
                                style: GoogleFonts.poppins(
                                  color: Colors.blue.shade400,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Amount Display
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.grey[800],
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.orange.withOpacity(0.3)),
            ),
            child: Column(
              children: [
                Text(
                  'Total Amount',
                  style: GoogleFonts.poppins(
                    color: Colors.white54,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'KSh ${amount.toInt()}',
                  style: GoogleFonts.poppins(
                    color: Colors.orange,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '≈ \$${(amount / 130).toStringAsFixed(2)} USD',
                  style: GoogleFonts.poppins(
                    color: Colors.white54,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Phone Number Input
          Text(
            'Enter M-Pesa Phone Number',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Colors.grey[800],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[700]!),
            ),
            child: TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              style: GoogleFonts.poppins(color: Colors.white, fontSize: 16),
              decoration: InputDecoration(
                hintText: '2547XXXXXXXX',
                hintStyle: GoogleFonts.poppins(color: Colors.grey[500]),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(16),
                suffixIcon: IconButton(
                  icon: Icon(Icons.contact_phone, color: Colors.grey[500]),
                  onPressed: () {
                    _phoneController.text = '254712345678'; // Test number
                  },
                ),
              ),
              onChanged: (value) {
                if (_errorMessage != null) {
                  setState(() {
                    _errorMessage = null;
                  });
                }
              },
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Enter your M-Pesa registered phone number (e.g., 254712345678)',
              style: GoogleFonts.poppins(color: Colors.white54, fontSize: 12),
            ),
          ),

          // Error Message
          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error, color: Colors.red.shade400, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: GoogleFonts.poppins(
                        color: Colors.red.shade400,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),

          // Payment Instructions
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.info, color: Colors.green.shade400, size: 20),
                    const SizedBox(width: 12),
                    Text(
                      'Payment Instructions',
                      style: GoogleFonts.poppins(
                        color: Colors.green.shade400,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '1. Ensure your M-Pesa PIN is ready\n'
                  '2. You will receive an STK Push on your phone\n'
                  '3. Enter your M-Pesa PIN to confirm payment\n'
                  '4. Wait for confirmation (automatic)\n'
                  '5. Payment will time out after 30 seconds',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 40),

          // Pay Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isProcessing ? null : _processPayment,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 4,
                shadowColor: Colors.green.withOpacity(0.3),
              ),
              child: _isProcessing
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Initiating...',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.phone_android),
                        const SizedBox(width: 12),
                        Text(
                          'Pay with M-Pesa',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),

          // Cancel Button
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: _cancelPayment,
              child: Text(
                'Cancel Payment',
                style: GoogleFonts.poppins(color: Colors.white54, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentProcessing() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: Stack(
                children: [
                  Center(
                    child: SizedBox(
                      width: 100,
                      height: 100,
                      child: CircularProgressIndicator(
                        strokeWidth: 4,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.orange.shade400,
                        ),
                        backgroundColor: Colors.orange.shade100.withOpacity(
                          0.2,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.green.shade600,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.phone_android,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'Awaiting Payment Confirmation',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                'Please check your phone and enter your M-Pesa PIN to complete the payment.\n\nPolling attempt: $_pollingAttempts/$_maxPollingAttempts',
                style: GoogleFonts.poppins(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.timer, color: Colors.orange.shade400, size: 24),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Processing Payment...',
                          style: GoogleFonts.poppins(
                            color: Colors.orange.shade400,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'This may take up to 30 seconds',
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
            const SizedBox(height: 32),
            SizedBox(
              width: 200,
              child: ElevatedButton.icon(
                onPressed: _cancelPayment,
                icon: const Icon(Icons.cancel),
                label: const Text('Cancel Payment'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentSuccess() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: Colors.green.shade600,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.4),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: const Icon(Icons.check, color: Colors.white, size: 60),
            ),
            const SizedBox(height: 32),
            Text(
              'Payment Successful!',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'You have successfully joined',
              style: GoogleFonts.poppins(color: Colors.white70, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              widget.event.title,
              style: GoogleFonts.poppins(
                color: Colors.orange.shade400,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.green.withOpacity(0.3)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.receipt, color: Colors.green.shade400),
                      const SizedBox(width: 12),
                      Text(
                        'Transaction ID',
                        style: GoogleFonts.poppins(
                          color: Colors.green.shade400,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _transactionId,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: 250,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade600,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 4,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.home),
                    const SizedBox(width: 12),
                    Text(
                      'Back to Home',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

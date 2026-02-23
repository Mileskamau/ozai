// payment_selection_page.dart - COMPLETE FIXED VERSION
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'models/events.dart';
import 'mpesa.dart';
import 'paypal_payment_page.dart';
import 'visa_payment_page.dart';
import 'team_manager.dart';

class PaymentSelectionPage extends StatefulWidget {
  final Event event;
  final String userId;
  final String username;
  final String? selectedTeam;

  const PaymentSelectionPage({
    super.key,
    required this.event,
    required this.userId,
    required this.username,
    this.selectedTeam,
  });

  @override
  State<PaymentSelectionPage> createState() => _PaymentSelectionPageState();
}

class _PaymentSelectionPageState extends State<PaymentSelectionPage> {
  String? _selectedMethod;
  bool _isProcessing = false;
  bool _checkingExisting = false;
  bool _hasPendingPayment = false;
  Map<String, dynamic>? _existingRegistration;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  final TeamManager _teamManager = TeamManager();

  final List<Map<String, dynamic>> _paymentMethods = [
    {
      'id': 'mpesa',
      'name': 'M-Pesa',
      'icon': Icons.phone_android,
      'color': Colors.green,
      'description': 'Mobile Money (Kenya)',
      'isAvailable': true,
    },
    {
      'id': 'paypal',
      'name': 'PayPal',
      'icon': Icons.payment,
      'color': Colors.blue,
      'description': 'Global Online Payments',
      'isAvailable': true,
    },
    {
      'id': 'visa',
      'name': 'Visa/Mastercard',
      'icon': Icons.credit_card,
      'color': Colors.orange,
      'description': 'Credit/Debit Cards',
      'isAvailable': true,
    },
  ];

  @override
  void initState() {
    super.initState();
    _checkExistingRegistration();
  }

  Future<void> _checkExistingRegistration() async {
    setState(() {
      _checkingExisting = true;
    });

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
          _existingRegistration = data;
        });

        final paymentStatus = data['paymentStatus'] ?? 'pending';
        final status = data['status'] ?? 'pending';

        print('📋 Existing registration found:');
        print('Payment Status: $paymentStatus');
        print('Status: $status');

        // Check if user already paid
        if (paymentStatus == 'completed' ||
            status == 'confirmed' ||
            status.contains('paid')) {
          _showAlreadyRegisteredDialog(data);
        } else if (paymentStatus == 'pending' ||
            paymentStatus == 'processing') {
          setState(() {
            _hasPendingPayment = true;
          });
        }
      }
    } catch (e) {
      print('❌ Error checking registration: $e');
    } finally {
      setState(() {
        _checkingExisting = false;
      });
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
            Text(
              'You are already registered for this event.',
              style: GoogleFonts.poppins(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withOpacity(0.3)),
              ),
              child: Column(
                children: [
                  Text(
                    'Payment Status:',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    data['paymentStatus'] ?? 'completed',
                    style: GoogleFonts.poppins(
                      color: Colors.green.shade400,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  if (data['teamName'] != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Team: ${data['teamName']}',
                      style: GoogleFonts.poppins(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  if (data['transactionId'] != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Transaction ID:',
                      style: GoogleFonts.poppins(
                        color: Colors.white70,
                        fontSize: 10,
                      ),
                    ),
                    Text(
                      data['transactionId'],
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 10,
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
              Navigator.pop(context, true); // Return with success
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade600,
              foregroundColor: Colors.white,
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

  Future<void> _navigateToPaymentPage() async {
    if (_selectedMethod == null) {
      _showErrorSnackBar('Please select a payment method');
      return;
    }

    if (widget.selectedTeam == null) {
      _showErrorSnackBar('No team selected. Please try again.');
      return;
    }

    // Check for pending payment
    if (_hasPendingPayment && _existingRegistration != null) {
      final shouldContinue = await _showPendingPaymentDialog();
      if (!shouldContinue) {
        return;
      }
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      switch (_selectedMethod) {
        case 'mpesa':
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => MpesaPaymentPage(
                event: widget.event,
                userId: widget.userId,
                username: widget.username,
                selectedTeam: widget.selectedTeam,
              ),
            ),
          );

          if (result == true) {
            // Payment was successful
            _showSuccessSnackBar('Successfully joined ${widget.event.title}!');
            Navigator.pop(context, true);
          } else {
            setState(() {
              _isProcessing = false;
            });
          }
          break;

        case 'paypal':
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PaypalPaymentPage(
                event: widget.event,
                userId: widget.userId,
                username: widget.username,
                selectedTeam: widget.selectedTeam,
              ),
            ),
          );

          if (result == true) {
            _completeTeamJoiningAfterPayment('paypal');
          } else {
            setState(() {
              _isProcessing = false;
            });
          }
          break;

        case 'visa':
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => VisaPaymentPage(
                event: widget.event,
                userId: widget.userId,
                username: widget.username,
                selectedTeam: widget.selectedTeam,
              ),
            ),
          );

          if (result == true) {
            _completeTeamJoiningAfterPayment('visa');
          } else {
            setState(() {
              _isProcessing = false;
            });
          }
          break;
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      _showErrorSnackBar('Error: $e');
    }
  }

  Future<bool> _showPendingPaymentDialog() async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: Colors.grey[900],
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Icon(Icons.pending_actions, color: Colors.orange.shade400),
                const SizedBox(width: 12),
                Text(
                  'Pending Payment Found ⚠️',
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
                  'You already have a pending payment for this event.',
                  style: GoogleFonts.poppins(color: Colors.white70),
                ),
                const SizedBox(height: 12),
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
                        'Status: ${_existingRegistration?['paymentStatus'] ?? 'pending'}',
                        style: GoogleFonts.poppins(
                          color: Colors.orange.shade400,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_existingRegistration?['transactionId'] != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Transaction: ${_existingRegistration!['transactionId']}',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Starting a new payment will cancel the existing one.',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(
                  'Cancel',
                  style: GoogleFonts.poppins(color: Colors.white54),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context, true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade600,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  'Start New Payment',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _completeTeamJoiningAfterPayment(String paymentMethod) async {
    try {
      // Use TeamManager to join team with payment ID
      final result = await _teamManager.joinTeam(
        eventId: widget.event.id,
        teamId: widget.selectedTeam!,
        userId: widget.userId,
        username: widget.username,
        paymentId: '${paymentMethod}_${DateTime.now().millisecondsSinceEpoch}',
        entryFee: widget.event.tournament_amount,
      );

      if (result['success'] == true) {
        _showSuccessSnackBar('Successfully joined ${widget.event.title}!');

        // Return success to previous page
        Navigator.pop(context, true);
      } else {
        _showErrorSnackBar(
          'Failed to complete registration: ${result['error']}',
        );
        setState(() {
          _isProcessing = false;
        });
      }
    } catch (e) {
      _showErrorSnackBar('Error completing registration: $e');
      setState(() {
        _isProcessing = false;
      });
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _cancelPayment() {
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
          'Select Payment Method',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _checkingExisting
          ? _buildLoading()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Pending Payment Warning
                  if (_hasPendingPayment) _buildPendingPaymentWarning(),

                  // Event Summary
                  _buildEventSummary(),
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
                          'KSh ${widget.event.tournament_amount.toInt()}',
                          style: GoogleFonts.poppins(
                            color: Colors.orange,
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '≈ \$${(widget.event.tournament_amount / 130).toStringAsFixed(2)} USD',
                          style: GoogleFonts.poppins(
                            color: Colors.white54,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Team Information (if selected)
                  if (widget.selectedTeam != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.blue.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.group, color: Colors.blue),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Selected Squad',
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Team ID: ${widget.selectedTeam}',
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
                  ],

                  // Payment Methods Header
                  Text(
                    'Choose Payment Method',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Payment Methods List
                  Column(
                    children: _paymentMethods.map((method) {
                      return _buildPaymentMethodCard(method);
                    }).toList(),
                  ),
                  const SizedBox(height: 32),

                  // Proceed Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isProcessing || _selectedMethod == null
                          ? null
                          : _navigateToPaymentPage,
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            _selectedMethod != null && !_isProcessing
                            ? Colors.orange.shade600
                            : Colors.grey[700],
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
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
                                  'Processing...',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              'Continue to Payment',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Security Info
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.security,
                          color: Colors.green.shade400,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Secure Payment',
                                style: GoogleFonts.poppins(
                                  color: Colors.green.shade400,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'All transactions are encrypted and secure',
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
                ],
              ),
            ),
    );
  }

  Widget _buildPendingPaymentWarning() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning, color: Colors.orange.shade400, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pending Payment Detected',
                  style: GoogleFonts.poppins(
                    color: Colors.orange.shade400,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'You have an incomplete payment. Starting a new one will cancel the existing payment.',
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
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Colors.orange),
          const SizedBox(height: 20),
          Text(
            'Checking registration status...',
            style: GoogleFonts.poppins(color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodCard(Map<String, dynamic> method) {
    final isSelected = _selectedMethod == method['id'];
    final isAvailable = method['isAvailable'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isSelected ? method['color'].withOpacity(0.2) : Colors.grey[800],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? method['color'] : Colors.white.withOpacity(0.1),
          width: isSelected ? 2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: isAvailable && !_isProcessing
              ? () {
                  setState(() {
                    _selectedMethod = method['id'];
                  });
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: method['color'].withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(method['icon'], color: method['color']),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            method['name'],
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (!isAvailable) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'Coming Soon',
                                style: GoogleFonts.poppins(
                                  color: Colors.red,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        method['description'],
                        style: GoogleFonts.poppins(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                if (isSelected)
                  Icon(Icons.check_circle, color: method['color'], size: 24)
                else
                  Icon(
                    Icons.radio_button_unchecked,
                    color: Colors.white30,
                    size: 24,
                  ),
              ],
            ),
          ),
        ),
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
                    Text(
                      '${eventDate.day}/${eventDate.month}/${eventDate.year}',
                      style: GoogleFonts.poppins(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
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

// visa_payment_page.dart
// ignore_for_file: unused_import, prefer_final_fields, avoid_print, use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:firebase_database/firebase_database.dart';
import 'models/events.dart';
import 'package:flutter/services.dart';

class VisaPaymentPage extends StatefulWidget {
  final Event event;
  final String userId;
  final String username;
  final String? selectedTeam;

  const VisaPaymentPage({
    super.key,
    required this.event,
    required this.userId,
    required this.username,
    this.selectedTeam,
  });

  @override
  State<VisaPaymentPage> createState() => _VisaPaymentPageState();
}

class _VisaPaymentPageState extends State<VisaPaymentPage> {
  final TextEditingController _cardNumberController = TextEditingController();
  final TextEditingController _expiryController = TextEditingController();
  final TextEditingController _cvvController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();

  bool _isLoading = false;
  bool _isProcessing = false;
  String _errorMessage = '';
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  // Card validation
  bool _isCardNumberValid = false;
  bool _isExpiryValid = false;
  bool _isCvvValid = false;
  bool _isNameValid = false;

  String? _cardType;

  @override
  void initState() {
    super.initState();
    _loadSavedCard();
    _cardNumberController.addListener(_validateCardNumber);
    _expiryController.addListener(_validateExpiry);
    _cvvController.addListener(_validateCvv);
    _nameController.addListener(_validateName);
  }

  @override
  void dispose() {
    _cardNumberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedCard() async {
    final prefs = await SharedPreferences.getInstance();
    final savedName = prefs.getString('card_name') ?? '';

    if (savedName.isNotEmpty) {
      setState(() {
        _nameController.text = savedName;
      });
    }
  }

  void _validateCardNumber() {
    final cardNumber = _cardNumberController.text.replaceAll(RegExp(r'\s'), '');

    // Detect card type
    if (cardNumber.startsWith('4')) {
      _cardType = 'visa';
    } else if (cardNumber.startsWith('5')) {
      _cardType = 'mastercard';
    } else {
      _cardType = null;
    }

    // Basic Luhn check
    bool isValid =
        _luhnCheck(cardNumber) &&
        cardNumber.length >= 13 &&
        cardNumber.length <= 19;

    setState(() {
      _isCardNumberValid = isValid;
      if (!isValid && cardNumber.isNotEmpty) {
        _errorMessage = 'Please enter a valid card number';
      } else {
        _errorMessage = '';
      }
    });

    // Format card number
    if (cardNumber.length <= 16) {
      final formatted = _formatCardNumber(cardNumber);
      if (formatted != _cardNumberController.text) {
        _cardNumberController.value = _cardNumberController.value.copyWith(
          text: formatted,
          selection: TextSelection.collapsed(offset: formatted.length),
        );
      }
    }
  }

  String _formatCardNumber(String input) {
    final clean = input.replaceAll(RegExp(r'\D'), '');
    final chunks = <String>[];
    for (var i = 0; i < clean.length; i += 4) {
      final end = i + 4 > clean.length ? clean.length : i + 4;
      chunks.add(clean.substring(i, end));
    }
    return chunks.join(' ');
  }

  bool _luhnCheck(String number) {
    int sum = 0;
    bool alternate = false;

    for (int i = number.length - 1; i >= 0; i--) {
      int digit = int.tryParse(number[i]) ?? 0;

      if (alternate) {
        digit *= 2;
        if (digit > 9) {
          digit = (digit % 10) + 1;
        }
      }

      sum += digit;
      alternate = !alternate;
    }

    return (sum % 10 == 0);
  }

  void _validateExpiry() {
    final expiry = _expiryController.text.replaceAll('/', '');

    bool isValid = expiry.length == 4;
    if (isValid) {
      final month = int.tryParse(expiry.substring(0, 2)) ?? 0;
      final year = int.tryParse('20${expiry.substring(2)}') ?? 0;

      final now = DateTime.now();
      final currentYear = now.year;
      final currentMonth = now.month;

      isValid =
          month >= 1 &&
          month <= 12 &&
          year >= currentYear &&
          (year > currentYear || month >= currentMonth);
    }

    setState(() {
      _isExpiryValid = isValid;
    });

    // Format expiry
    if (expiry.length <= 4) {
      final formatted = expiry.length >= 2
          ? '${expiry.substring(0, 2)}/${expiry.substring(2)}'
          : expiry;
      if (formatted != _expiryController.text) {
        _expiryController.value = _expiryController.value.copyWith(
          text: formatted,
          selection: TextSelection.collapsed(offset: formatted.length),
        );
      }
    }
  }

  void _validateCvv() {
    final cvv = _cvvController.text;
    bool isValid = cvv.length == 3 || (_cardType == 'amex' && cvv.length == 4);

    setState(() {
      _isCvvValid = isValid;
    });
  }

  void _validateName() {
    final name = _nameController.text.trim();
    setState(() {
      _isNameValid = name.length >= 3 && name.contains(' ');
    });
  }

  Future<void> _saveCardName() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('card_name', _nameController.text.trim());
  }

  Future<void> _processCardPayment() async {
    if (!_isCardNumberValid ||
        !_isExpiryValid ||
        !_isCvvValid ||
        !_isNameValid) {
      setState(() {
        _errorMessage = 'Please fill in all card details correctly';
      });
      return;
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = '';
    });

    try {
      await _saveCardName();

      // Create transaction ID
      final transactionId =
          'CARD${widget.event.id}_${widget.userId}_${DateTime.now().millisecondsSinceEpoch}';

      // Create pending payment record
      await _createPendingPaymentRecord(transactionId);

      // Simulate payment processing
      await Future.delayed(const Duration(seconds: 2));

      // Show processing dialog
      _showProcessingDialog(transactionId);
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      _showErrorDialog('Payment Error', 'Failed to process card payment: $e');
    }
  }

  Future<void> _createPendingPaymentRecord(String transactionId) async {
    try {
      // Mask card number for security
      final cardNumber = _cardNumberController.text;
      final lastFour = cardNumber
          .replaceAll(RegExp(r'\s'), '')
          .substring(cardNumber.length - 4);

      await _database
          .child('event_participants')
          .child(widget.event.id)
          .child(widget.userId)
          .set({
            'userId': widget.userId,
            'username': widget.username,
            'eventId': widget.event.id,
            'selectedTeam': widget.selectedTeam,
            'paymentStatus': 'processing',
            'paymentMethod': 'card',
            'cardType': _cardType,
            'transactionId': transactionId,
            'amount': widget.event.tournament_amount,
            'cardLastFour': lastFour,
            'joinedAt': ServerValue.timestamp,
            'status': 'payment_processing',
          });

      await _database.child('card_payments').push().set({
        'eventId': widget.event.id,
        'userId': widget.userId,
        'username': widget.username,
        'amount': widget.event.tournament_amount,
        'amountUSD': (widget.event.tournament_amount / 130).toStringAsFixed(2),
        'transactionId': transactionId,
        'cardType': _cardType,
        'cardLastFour': lastFour,
        'status': 'processing',
        'timestamp': ServerValue.timestamp,
        'selectedTeam': widget.selectedTeam,
      });

      print('Card payment record created');
    } catch (e) {
      print('Error creating card payment record: $e');
      rethrow;
    }
  }

  void _showProcessingDialog(String transactionId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          // Simulate processing steps
          Future.delayed(const Duration(seconds: 3), () {
            _completePayment(transactionId);
          });

          return AlertDialog(
            backgroundColor: Colors.grey[800],
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 80,
                  height: 80,
                  child: Stack(
                    children: [
                      CircularProgressIndicator(
                        strokeWidth: 4,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.orange.shade400,
                        ),
                      ),
                      Center(
                        child: Icon(
                          _cardType == 'visa'
                              ? Icons.credit_card
                              : Icons.payment,
                          color: Colors.orange.shade400,
                          size: 40,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Processing Payment...',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Please wait while we process your card payment.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(color: Colors.white70),
                ),

                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildProcessingStep(1, 'Validating Card', true),
                    SizedBox(
                      width: 40,
                      child: Divider(
                        color: Colors.orange.shade400,
                        thickness: 2,
                      ),
                    ),
                    _buildProcessingStep(2, 'Processing', false),
                    SizedBox(
                      width: 40,
                      child: Divider(color: Colors.grey, thickness: 2),
                    ),
                    _buildProcessingStep(3, 'Complete', false),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildProcessingStep(int step, String label, bool isActive) {
    return Column(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: isActive ? Colors.orange.shade400 : Colors.grey[700],
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              '$step',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: GoogleFonts.poppins(
            color: isActive ? Colors.orange.shade400 : Colors.white70,
            fontSize: 10,
          ),
        ),
      ],
    );
  }

  Future<void> _completePayment(String transactionId) async {
    try {
      // Update payment status to completed
      await _database
          .child('event_participants')
          .child(widget.event.id)
          .child(widget.userId)
          .update({
            'paymentStatus': 'completed',
            'status': 'paid_pending_team',
          });

      await _database
          .child('card_payments')
          .orderByChild('transactionId')
          .equalTo(transactionId)
          .once()
          .then((snapshot) {
            if (snapshot.snapshot.exists) {
              final data = Map<String, dynamic>.from(
                snapshot.snapshot.value as Map<dynamic, dynamic>,
              );
              final key = data.keys.first;
              _database.child('card_payments').child(key).update({
                'status': 'completed',
              });
            }
          });

      // Navigate back and show success
      Navigator.pop(context); // Close processing dialog
      Navigator.pop(context, true); // Return to previous page with success
    } catch (e) {
      print('Error completing payment: $e');
      _showErrorDialog('Payment Error', 'Failed to complete payment');
    }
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
        content: Text(
          message,
          style: GoogleFonts.poppins(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'OK',
              style: GoogleFonts.poppins(
                color: Colors.orange.shade400,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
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
          'Card Payment',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _isLoading ? _buildLoadingState() : _buildPaymentForm(),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Colors.orange, strokeWidth: 3),
          const SizedBox(height: 20),
          Text(
            'Loading Payment Form...',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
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
                colors: [Colors.orange.shade800, Colors.orange.shade600],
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
                Text(
                  '\$$usdAmount USD',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '≈ KSh ${widget.event.tournament_amount.toInt()} KES',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Card Details Form
          Text(
            'Card Details',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),

          // Card Number
          Text(
            'Card Number',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _cardNumberController,
            keyboardType: TextInputType.number,
            style: GoogleFonts.poppins(color: Colors.white),
            decoration: InputDecoration(
              hintText: '1234 5678 9012 3456',
              hintStyle: GoogleFonts.poppins(color: Colors.white54),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.orange.shade400, width: 2),
              ),
              prefixIcon: _cardType != null
                  ? Image.asset(
                      _cardType == 'visa'
                          ? 'assets/visa.png'
                          : 'assets/mastercard.png',
                      width: 24,
                      height: 24,
                    )
                  : Icon(Icons.credit_card, color: Colors.orange.shade400),
              suffixIcon: _isCardNumberValid
                  ? Icon(Icons.check_circle, color: Colors.green.shade400)
                  : null,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(19),
            ],
          ),
          const SizedBox(height: 16),

          // Row for Expiry and CVV
          Row(
            children: [
              // Expiry Date
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Expiry Date',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _expiryController,
                      keyboardType: TextInputType.number,
                      style: GoogleFonts.poppins(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'MM/YY',
                        hintStyle: GoogleFonts.poppins(color: Colors.white54),
                        filled: true,
                        fillColor: Colors.grey[800],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.orange.shade400,
                            width: 2,
                          ),
                        ),
                        suffixIcon: _isExpiryValid
                            ? Icon(
                                Icons.check_circle,
                                color: Colors.green.shade400,
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),

              // CVV
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CVV',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _cvvController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      style: GoogleFonts.poppins(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: '123',
                        hintStyle: GoogleFonts.poppins(color: Colors.white54),
                        filled: true,
                        fillColor: Colors.grey[800],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.orange.shade400,
                            width: 2,
                          ),
                        ),
                        suffixIcon: _isCvvValid
                            ? Icon(
                                Icons.check_circle,
                                color: Colors.green.shade400,
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Cardholder Name
          Text(
            'Cardholder Name',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            style: GoogleFonts.poppins(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'John Doe',
              hintStyle: GoogleFonts.poppins(color: Colors.white54),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.orange.shade400, width: 2),
              ),
              suffixIcon: _isNameValid
                  ? Icon(Icons.check_circle, color: Colors.green.shade400)
                  : null,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
          if (_errorMessage.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _errorMessage,
              style: GoogleFonts.poppins(
                color: Colors.red.shade400,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 32),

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
                Icon(Icons.lock, color: Colors.green.shade400, size: 24),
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
                        'Your card details are encrypted and secure. We never store your full card number.',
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

          // Accepted Cards
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Accepted Cards',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildCardIcon('assets/visa.png', 'Visa'),
                  const SizedBox(width: 16),
                  _buildCardIcon('assets/mastercard.png', 'Mastercard'),
                  const SizedBox(width: 16),
                  _buildCardIcon('assets/amex.png', 'Amex'),
                ],
              ),
            ],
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
                  onPressed: _isProcessing ? null : _processCardPayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isProcessing
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Pay \$${usdAmount}',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCardIcon(String assetPath, String label) {
    return Column(
      children: [
        Container(
          width: 50,
          height: 30,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Center(
            child: Text(
              label[0],
              style: GoogleFonts.poppins(
                color: Colors.black,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.poppins(color: Colors.white70, fontSize: 10),
        ),
      ],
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

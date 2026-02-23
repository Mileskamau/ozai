// ignore_for_file: deprecated_member_use, use_key_in_widget_constructors, avoid_print, use_build_context_synchronously, unused_local_variable, unused_field, unused_element, unused_import

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'chat_settings_dialog.dart';
import 'events.dart' as events_screen;
import 'mpesa.dart' as mpesa_page;
import 'models/events.dart';
import 'team_selection_page.dart';
import 'payment_selection_page.dart';
import 'paypal_payment_page.dart';
import 'visa_payment_page.dart';
import 'team_manager.dart';

class HomePage extends StatefulWidget {
  final String username;

  const HomePage({super.key, required this.username});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  List<Event> _events = [];
  List<Event> _featuredEvents = [];
  bool _isLoading = true;
  String _userId = '';
  Map<String, bool> _userJoinedEvents = {};

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _fetchEvents();
  }

  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _userId = prefs.getString('userId') ?? '';
    });
  }

  Future<void> _fetchEvents() async {
    try {
      final snapshot = await _database.child('events').get();
      if (snapshot.exists) {
        final eventsMap = snapshot.value as Map<dynamic, dynamic>;
        final List<Event> events = [];
        final List<Event> featuredEvents = [];

        eventsMap.forEach((key, value) {
          final eventData = Map<String, dynamic>.from(
            value as Map<dynamic, dynamic>,
          );

          // Use the Event.fromMap factory constructor
          final event = Event.fromMap(eventData, key.toString());

          events.add(event);
          if (event.isFeatured) {
            featuredEvents.add(event);
          }
        });

        setState(() {
          _events = events;
          _featuredEvents = featuredEvents;
          _isLoading = false;
        });

        // Check which events user has joined
        _checkUserJoinedEvents();
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching events: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _checkUserJoinedEvents() async {
    try {
      Map<String, bool> joinedEvents = {};
      for (var event in _events) {
        final participantSnapshot = await _database
            .child('event_participants')
            .child(event.id)
            .child(_userId)
            .get();

        joinedEvents[event.id] = participantSnapshot.exists;
      }

      setState(() {
        _userJoinedEvents = joinedEvents;
      });
    } catch (e) {
      print('Error checking joined events: $e');
    }
  }

  Future<bool> _checkIfUserJoined(String eventId) async {
    try {
      final participantSnapshot = await _database
          .child('event_participants')
          .child(eventId)
          .child(_userId)
          .get();
      return participantSnapshot.exists;
    } catch (e) {
      print('Error checking if user joined: $e');
      return false;
    }
  }

  // Refresh events
  Future<void> _refreshEvents() async {
    setState(() {
      _isLoading = true;
    });
    await _fetchEvents();
  }

  // Navigation to Events Page
  void _navigateToEventsPage() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => events_screen.EventsPage(
          events: _events,
          username: widget.username,
          userId: _userId,
        ),
      ),
    );
  }

  // Updated _joinEvent method
  Future<void> _joinEvent(Event event) async {
    // Check if user has already joined this event
    final hasJoined = _userJoinedEvents[event.id] ?? false;
    if (hasJoined) {
      _showSnackBar('You have already joined this event!');
      return;
    }

    // Check if event is full
    if (event.currentParticipants >= event.maxParticipants) {
      _showSnackBar('This event is already full!');
      return;
    }

    // For ALL events (paid or free), navigate to TeamSelectionPage FIRST
    final teamSelectionResult = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TeamSelectionPage(
          eventId: event.id,
          eventTitle: event.title,
          userId: _userId,
          username: widget.username,
          entryFee: event.tournament_amount,
          isPaidEvent: event.tournament_amount > 0,
        ),
      ),
    );

    // Check if team was selected successfully
    if (teamSelectionResult != null && teamSelectionResult['success'] == true) {
      final selectedTeamId = teamSelectionResult['teamId'];

      if (event.tournament_amount > 0) {
        // Paid event - navigate to payment with selected team
        await _initiatePayment(event, selectedTeamId);
      } else {
        // Free event - show success message
        _showSnackBar('Successfully joined ${event.title}!');

        // Update local state
        setState(() {
          _userJoinedEvents[event.id] = true;
        });

        // Refresh events to update participant count
        await _refreshEvents();
      }
    }
  }

  // Updated payment initiation
  Future<void> _initiatePayment(Event event, String selectedTeamId) async {
    // Use the PaymentSelectionPage for payment method selection
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PaymentSelectionPage(
          event: event,
          userId: _userId,
          username: widget.username,
          selectedTeam: selectedTeamId,
        ),
      ),
    );

    if (result == true) {
      _showSnackBar('Payment successful! You have joined ${event.title}');

      // Update local state
      setState(() {
        _userJoinedEvents[event.id] = true;
      });

      // Refresh events
      await _refreshEvents();
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Bottom Navigation Items - Enhanced Design
  final List<BottomNavigationBarItem> _navItems = [
    BottomNavigationBarItem(
      icon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.grey.shade100.withOpacity(0.3),
        ),
        child: const Icon(Icons.home_outlined, size: 22),
      ),
      activeIcon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.orange.shade400, Colors.orange.shade700],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.orange.withOpacity(0.4),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: const Icon(Icons.home_rounded, color: Colors.white, size: 22),
      ),
      label: 'Home',
    ),
    BottomNavigationBarItem(
      icon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.grey.shade100.withOpacity(0.3),
        ),
        child: const Icon(Icons.chat_outlined, size: 22),
      ),
      activeIcon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blue.shade500, Colors.indigo.shade600],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.blue.withOpacity(0.4),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: const Icon(Icons.chat_rounded, color: Colors.white, size: 22),
      ),
      label: 'Chats',
    ),
    BottomNavigationBarItem(
      icon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.grey.shade100.withOpacity(0.3),
        ),
        child: const Icon(Icons.view_comfy_alt_outlined, size: 22),
      ),
      activeIcon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.green.shade500, Colors.teal.shade600],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.green.withOpacity(0.4),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: const Icon(
          Icons.view_comfy_alt_rounded,
          color: Colors.white,
          size: 22,
        ),
      ),
      label: 'Tools',
    ),
    BottomNavigationBarItem(
      icon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.grey.shade100.withOpacity(0.3),
        ),
        child: const Icon(Icons.shopping_cart_outlined, size: 22),
      ),
      activeIcon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.purple.shade500, Colors.pink.shade600],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.purple.withOpacity(0.4),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: const Icon(
          Icons.shopping_cart_rounded,
          color: Colors.white,
          size: 22,
        ),
      ),
      label: 'Shop',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.grey[900],
      appBar: _buildCustomAppBar(),
      drawer: _buildDrawerMenu(),
      body: _buildBody(),
      bottomNavigationBar: _buildModernBottomNav(),
    );
  }

  Widget _buildBody() {
    // If chats tab is selected, show chats page
    if (_currentIndex == 1) {
      return Center(
        child: Text(
          'Chats Page - Coming Soon!',
          style: GoogleFonts.poppins(color: Colors.white, fontSize: 18),
        ),
      );
    }

    // Original home page content for other tabs
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.orange),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshEvents,
      backgroundColor: Colors.grey[900],
      color: Colors.orange,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome Section
            _buildWelcomeSection(),
            const SizedBox(height: 24),

            // Featured Events Section
            if (_featuredEvents.isNotEmpty) ...[
              _buildSectionHeader(
                title: 'Featured Events',
                onSeeAll: _navigateToEventsPage,
              ),
              const SizedBox(height: 16),
              _buildFeaturedEvents(),
              const SizedBox(height: 24),
            ],

            // All Events Section
            _buildSectionHeader(
              title: 'Upcoming Events',
              onSeeAll: _navigateToEventsPage,
            ),
            const SizedBox(height: 16),
            _buildEventsGrid(),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.orange.shade600, Colors.red.shade600],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back,',
                  style: GoogleFonts.poppins(color: Colors.white, fontSize: 16),
                ),
                Text(
                  widget.username,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Ready to join the next tournament?',
                  style: GoogleFonts.poppins(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              color: Colors.white,
              size: 40,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({required String title, VoidCallback? onSeeAll}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (onSeeAll != null)
          TextButton(
            onPressed: onSeeAll,
            child: Text(
              'See All',
              style: GoogleFonts.poppins(
                color: Colors.orange.shade400,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFeaturedEvents() {
    return SizedBox(
      height: 200,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _featuredEvents.length,
        itemBuilder: (context, index) {
          return _buildFeaturedEventCard(_featuredEvents[index]);
        },
      ),
    );
  }

  Widget _buildFeaturedEventCard(Event event) {
    final isFull = event.currentParticipants >= event.maxParticipants;
    final isFree = event.tournament_amount == 0;
    final DateTime eventDate = DateTime.parse(event.date);
    final now = DateTime.now();
    final isUpcoming = eventDate.isAfter(now);
    final hasJoined = _userJoinedEvents[event.id] ?? false;

    return Container(
      width: 280,
      height: 300,
      margin: const EdgeInsets.only(right: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Event Image with improved loading
          _buildEventImage(event, height: 200, borderRadius: 16),

          // Gradient Overlay
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Colors.black.withOpacity(0.8), Colors.transparent],
              ),
            ),
          ),

          // Content
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,

              children: [
                Text(
                  event.title,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.calendar_today, color: Colors.white54, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      '${eventDate.day}/${eventDate.month}/${eventDate.year}',
                      style: GoogleFonts.poppins(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Icon(Icons.people, color: Colors.white54, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      '${event.currentParticipants}/${event.maxParticipants}',
                      style: GoogleFonts.poppins(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isFree
                          ? 'FREE'
                          : 'KSh ${event.tournament_amount.toInt()}',
                      style: GoogleFonts.poppins(
                        color: hasJoined
                            ? Colors.grey
                            : isFree
                            ? Colors.green
                            : Colors.orange,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ElevatedButton(
                      onPressed: isFull || !isUpcoming || hasJoined
                          ? null
                          : () => _joinEvent(event),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: hasJoined
                            ? Colors.grey
                            : isFree
                            ? Colors.green
                            : Colors.orange,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        hasJoined
                            ? 'JOINED'
                            : isFull
                            ? 'FULL'
                            : !isUpcoming
                            ? 'ENDED'
                            : 'JOIN',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventsGrid() {
    final upcomingEvents = _events.where((event) {
      final eventDate = DateTime.parse(event.date);
      return eventDate.isAfter(DateTime.now());
    }).toList();

    if (upcomingEvents.isEmpty) {
      return _buildEmptyState();
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.8,
      ),
      itemCount: upcomingEvents.length,
      itemBuilder: (context, index) {
        return _buildEventCard(upcomingEvents[index]);
      },
    );
  }

  Widget _buildEventCard(Event event) {
    final isFull = event.currentParticipants >= event.maxParticipants;
    final isFree = event.tournament_amount == 0;
    final DateTime eventDate = DateTime.parse(event.date);
    final now = DateTime.now();
    final isUpcoming = eventDate.isAfter(now);
    final hasJoined = _userJoinedEvents[event.id] ?? false;

    // Responsive design
    final screenWidth = MediaQuery.of(context).size.width;
    final bool isSmallScreen = screenWidth < 360;

    return GestureDetector(
      onTap: () => _showEventDetails(event),
      child: Container(
        constraints: BoxConstraints(
          minHeight: screenWidth * 0.4, // Responsive minimum height
        ),
        decoration: BoxDecoration(
          color: Colors.grey[800],
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Event Image - Responsive height
            Container(
              height:
                  screenWidth * 0.25, // Responsive height based on screen width
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
                image: event.thumbnail.isNotEmpty
                    ? DecorationImage(
                        image: NetworkImage(event.thumbnail),
                        fit: BoxFit.cover,
                      )
                    : null,
                color: event.thumbnail.isEmpty ? Colors.grey[700] : null,
              ),
              child: event.thumbnail.isEmpty
                  ? Center(
                      child: Icon(
                        Icons.emoji_events,
                        size: isSmallScreen ? 30 : 40,
                        color: Colors.grey[500],
                      ),
                    )
                  : null,
            ),

            // Event Details - Flexible content
            Flexible(
              child: Padding(
                padding: EdgeInsets.all(isSmallScreen ? 8 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.title,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: isSmallScreen ? 12 : 14,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: isSmallScreen ? 4 : 8),
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today,
                              color: Colors.white54,
                              size: isSmallScreen ? 10 : 12,
                            ),
                            SizedBox(width: isSmallScreen ? 2 : 4),
                            Text(
                              '${eventDate.day}/${eventDate.month}',
                              style: GoogleFonts.poppins(
                                color: Colors.white54,
                                fontSize: isSmallScreen ? 9 : 10,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(height: isSmallScreen ? 4 : 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isFree
                              ? 'FREE'
                              : 'KSh ${event.tournament_amount.toInt()}',
                          style: GoogleFonts.poppins(
                            color: hasJoined
                                ? Colors.grey
                                : isFree
                                ? Colors.green
                                : Colors.orange,
                            fontSize: isSmallScreen ? 12 : 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isSmallScreen ? 6 : 8,
                            vertical: isSmallScreen ? 3 : 4,
                          ),
                          decoration: BoxDecoration(
                            color: hasJoined
                                ? Colors.grey.withOpacity(0.3)
                                : isUpcoming
                                ? Colors.green.withOpacity(0.2)
                                : Colors.red.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            hasJoined
                                ? 'JOINED'
                                : isUpcoming
                                ? 'Live'
                                : 'Ended',
                            style: GoogleFonts.poppins(
                              color: hasJoined
                                  ? Colors.grey
                                  : isUpcoming
                                  ? Colors.green
                                  : Colors.red,
                              fontSize: isSmallScreen ? 9 : 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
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

  // Improved image loading widget
  Widget _buildEventImage(
    Event event, {
    required double height,
    required double borderRadius,
  }) {
    if (event.thumbnail.isEmpty || !event.thumbnail.startsWith('http')) {
      return _buildPlaceholderImage(height: height, borderRadius: borderRadius);
    }

    return ClipRRect(
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(borderRadius),
        topRight: Radius.circular(borderRadius),
      ),
      child: Image.network(
        event.thumbnail,
        width: double.infinity,
        height: height,
        fit: BoxFit.cover,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) {
            return child;
          }
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
            child: child,
          );
        },
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) {
            return child;
          }
          return Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.grey[700],
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(borderRadius),
                topRight: Radius.circular(borderRadius),
              ),
            ),
            child: Center(
              child: CircularProgressIndicator(
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                    : null,
                color: Colors.orange,
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return _buildPlaceholderImage(
            height: height,
            borderRadius: borderRadius,
          );
        },
      ),
    );
  }

  Widget _buildPlaceholderImage({
    double height = 200,
    double borderRadius = 16,
  }) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.grey[700],
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(borderRadius),
          topRight: Radius.circular(borderRadius),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.emoji_events, color: Colors.grey[500], size: 40),
          const SizedBox(height: 8),
          Text(
            'No Image',
            style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(40),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.emoji_events, size: 80, color: Colors.grey[600]),
            const SizedBox(height: 20),
            Text(
              'No Events Available',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Check back later for new tournaments',
              style: GoogleFonts.poppins(color: Colors.grey[400]),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _refreshEvents,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              child: Text('Refresh', style: GoogleFonts.poppins()),
            ),
          ],
        ),
      ),
    );
  }

  void _showEventDetails(Event event) {
    final hasJoined = _userJoinedEvents[event.id] ?? false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.grey[900],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => EventDetailsBottomSheet(
        event: event,
        userId: _userId,
        username: widget.username,
        onJoin: () => _joinEvent(event),
        hasJoined: hasJoined,
      ),
    );
  }

  PreferredSizeWidget _buildCustomAppBar() {
    return AppBar(
      backgroundColor: Colors.grey[900],
      elevation: 0,
      leading: IconButton(
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.2)),
          ),
          child: const Icon(Icons.menu_rounded, color: Colors.white),
        ),
        onPressed: () => _scaffoldKey.currentState!.openDrawer(),
      ),
      title: Text(
        _getAppBarTitle(),
        style: GoogleFonts.poppins(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 20,
        ),
      ),
      centerTitle: true,
      actions: [
        // Refresh Button
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.2)),
            ),
            child: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
          onPressed: _refreshEvents,
        ),
        const SizedBox(width: 8),

        // Notification Icon
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.2)),
            ),
            child: Stack(
              children: [
                const Icon(
                  Icons.notifications_outlined,
                  color: Colors.white,
                  size: 22,
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          onPressed: () {
            // Handle notifications
          },
        ),
        const SizedBox(width: 8),

        // Profile Icon with Menu
        PopupMenuButton<String>(
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.orange.shade400, Colors.red.shade400],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(0.3),
                width: 2,
              ),
            ),
            child: const Icon(Icons.person, color: Colors.white, size: 20),
          ),
          onSelected: (value) => _handleProfileMenuSelection(value, context),
          itemBuilder: (BuildContext context) => [
            PopupMenuItem(
              value: 'profile',
              child: Row(
                children: [
                  Icon(Icons.person, color: Colors.grey[700]),
                  const SizedBox(width: 12),
                  Text('My Profile', style: GoogleFonts.poppins()),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'wallet',
              child: Row(
                children: [
                  Icon(Icons.wallet, color: Colors.grey[700]),
                  const SizedBox(width: 12),
                  Text('Wallet', style: GoogleFonts.poppins()),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'orders',
              child: Row(
                children: [
                  Icon(Icons.shopping_bag, color: Colors.grey[700]),
                  const SizedBox(width: 12),
                  Text('My Orders', style: GoogleFonts.poppins()),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'chat_settings',
              child: Row(
                children: [
                  Icon(Icons.chat, color: Colors.grey[700]),
                  const SizedBox(width: 12),
                  Text('Chat Settings', style: GoogleFonts.poppins()),
                ],
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'logout',
              child: Row(
                children: [
                  Icon(Icons.logout, color: Colors.red.shade400),
                  const SizedBox(width: 12),
                  Text(
                    'Logout',
                    style: GoogleFonts.poppins(color: Colors.red.shade400),
                  ),
                ],
              ),
            ),
          ],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        const SizedBox(width: 16),
      ],
    );
  }

  Widget _buildDrawerMenu() {
    return Drawer(
      backgroundColor: Colors.grey[900],
      child: SingleChildScrollView(
        child: Column(
          children: [
            // Drawer Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(
                top: 60,
                bottom: 20,
                left: 20,
                right: 20,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade600, Colors.red.shade600],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile Section
                  Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.person,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.username,
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Premium Member',
                              style: GoogleFonts.poppins(
                                color: Colors.white.withOpacity(0.8),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Balance Section
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Wallet Balance',
                              style: GoogleFonts.poppins(
                                color: Colors.white.withOpacity(0.8),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '\$245.50',
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Add Funds',
                            style: GoogleFonts.poppins(
                              color: Colors.orange.shade600,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Menu Items
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  _buildDrawerItem(
                    icon: Icons.emoji_events,
                    title: 'Tournaments',
                    subtitle: 'Join competitive events',
                    onTap: _navigateToEventsPage,
                  ),
                  _buildDrawerItem(
                    icon: Icons.leaderboard,
                    title: 'Leaderboard',
                    subtitle: 'Top players rankings',
                    onTap: () {},
                  ),
                  _buildDrawerItem(
                    icon: Icons.chat,
                    title: 'Chat Groups',
                    subtitle: 'Join chat communities',
                    onTap: () {},
                  ),
                  _buildDrawerItem(
                    icon: Icons.history,
                    title: 'My Events',
                    subtitle: 'Event participation history',
                    onTap: () {},
                  ),
                  _buildDrawerItem(
                    icon: Icons.local_offer,
                    title: 'Rewards',
                    subtitle: 'Earn and claim prizes',
                    onTap: () {},
                  ),

                  const SizedBox(height: 20),
                  const Divider(color: Colors.white30),
                  const SizedBox(height: 10),

                  _buildDrawerItem(
                    icon: Icons.help_center,
                    title: 'Help & Support',
                    subtitle: 'Get assistance',
                    onTap: () {},
                  ),
                  _buildDrawerItem(
                    icon: Icons.settings,
                    title: 'Settings',
                    subtitle: 'App preferences',
                    onTap: () {},
                  ),
                  _buildDrawerItem(
                    icon: Icons.info,
                    title: 'About',
                    subtitle: 'App information',
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.orange.withOpacity(0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.orange.shade400, size: 20),
        ),
        title: Text(
          title,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: GoogleFonts.poppins(color: Colors.white60, fontSize: 11),
        ),
        trailing: Icon(Icons.chevron_right_rounded, color: Colors.white30),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
    );
  }

  Widget _buildModernBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
        border: Border(
          top: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(_navItems.length, (index) {
            final item = _navItems[index];
            final isActive = index == _currentIndex;

            return GestureDetector(
              onTap: () {
                setState(() => _currentIndex = index);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: isActive
                      ? LinearGradient(
                          colors: _getGradientColors(index),
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  borderRadius: BorderRadius.circular(16),
                  border: isActive
                      ? null
                      : Border.all(color: Colors.transparent),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    isActive ? item.activeIcon : item.icon,
                    const SizedBox(height: 4),
                    Text(
                      item.label!,
                      style: GoogleFonts.poppins(
                        color: isActive ? Colors.white : Colors.white60,
                        fontSize: 10,
                        fontWeight: isActive
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  List<Color> _getGradientColors(int index) {
    switch (index) {
      case 0:
        return [Colors.orange.shade600, Colors.red.shade600];
      case 1:
        return [Colors.blue.shade600, Colors.purple.shade600];
      case 2:
        return [Colors.green.shade600, Colors.teal.shade600];
      case 3:
        return [Colors.purple.shade600, Colors.pink.shade600];
      default:
        return [Colors.orange.shade600, Colors.red.shade600];
    }
  }

  String _getAppBarTitle() {
    switch (_currentIndex) {
      case 0:
        return 'My Events';
      case 1:
        return 'Chats';
      case 2:
        return 'Tools';
      case 3:
        return 'Shop';
      default:
        return 'My Events';
    }
  }

  void _handleProfileMenuSelection(String value, BuildContext context) {
    switch (value) {
      case 'profile':
        setState(() => _currentIndex = 3);
        break;
      case 'wallet':
        // Navigate to wallet page
        break;
      case 'orders':
        // Navigate to orders page
        break;
      case 'chat_settings':
        break;
      case 'logout':
        _showLogoutDialog(context);
        break;
    }
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[800],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Logout',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Are you sure you want to logout?',
          style: GoogleFonts.poppins(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Implement logout logic
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
            ),
            child: Text('Logout', style: GoogleFonts.poppins()),
          ),
        ],
      ),
    );
  }
}

// Event Details Bottom Sheet Widget (Updated)
class EventDetailsBottomSheet extends StatelessWidget {
  final Event event;
  final String userId;
  final String username;
  final VoidCallback onJoin;
  final bool hasJoined;

  const EventDetailsBottomSheet({
    super.key,
    required this.event,
    required this.userId,
    required this.username,
    required this.onJoin,
    required this.hasJoined,
  });

  @override
  Widget build(BuildContext context) {
    final DateTime eventDate = DateTime.parse(event.date);
    final isFull = event.currentParticipants >= event.maxParticipants;
    final isFree = event.tournament_amount == 0;
    final now = DateTime.now();
    final isUpcoming = eventDate.isAfter(now);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 60,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[600],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Event Image
            Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                image: event.thumbnail.isNotEmpty
                    ? DecorationImage(
                        image: NetworkImage(event.thumbnail),
                        fit: BoxFit.cover,
                      )
                    : null,
                color: event.thumbnail.isEmpty ? Colors.grey[800] : null,
              ),
              child: event.thumbnail.isEmpty
                  ? Center(
                      child: Icon(
                        Icons.emoji_events,
                        size: 60,
                        color: Colors.grey[600],
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 20),

            // Event Title
            Text(
              event.title,
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            // Event Details Grid
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 3,
              children: [
                _buildDetailItem(
                  Icons.calendar_today,
                  'Date',
                  '${eventDate.day}/${eventDate.month}/${eventDate.year}',
                ),
                _buildDetailItem(
                  Icons.people,
                  'Participants',
                  '${event.currentParticipants}/${event.maxParticipants}',
                ),
                _buildDetailItem(
                  Icons.emoji_events,
                  'Prize Pool',
                  event.prizePool,
                ),
                _buildDetailItem(Icons.person, 'Organizer', event.organizer),
              ],
            ),
            const SizedBox(height: 20),

            // Description
            Text(
              'Description',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              event.description,
              style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 20),

            // Rules
            Text(
              'Rules',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              event.rules,
              style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 30),

            // Join Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isFull || !isUpcoming || hasJoined ? null : onJoin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: hasJoined
                      ? Colors.grey
                      : isFree
                      ? Colors.green
                      : Colors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  hasJoined
                      ? 'ALREADY JOINED'
                      : isFull
                      ? 'EVENT FULL'
                      : !isUpcoming
                      ? 'EVENT ENDED'
                      : isFree
                      ? 'JOIN FOR FREE'
                      : 'JOIN EVENT',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailItem(IconData icon, String title, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[800],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.orange, size: 20),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(color: Colors.white70, fontSize: 12),
              ),
              Text(
                value,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

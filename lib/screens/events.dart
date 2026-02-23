// ignore_for_file: unused_import, deprecated_member_use, non_constant_identifier_names, prefer_final_fields, avoid_print, use_build_context_synchronously, unused_local_variable, unused_element

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'models/events.dart'; // Import the Event model from models
import 'team_selection_page.dart';
import 'mpesa.dart' as mpesa_page;
import 'team_manager.dart';

class EventDetailsBottomSheet extends StatefulWidget {
  final Event event;
  final String userId;
  final String username;
  final VoidCallback onJoin; // Changed from Function(int?)
  final bool hasJoined;
  final Map<String, dynamic>? teamInfo;

  const EventDetailsBottomSheet({
    super.key,
    required this.event,
    required this.userId,
    required this.username,
    required this.onJoin,
    required this.hasJoined,
    this.teamInfo,
  });

  @override
  State<EventDetailsBottomSheet> createState() =>
      _EventDetailsBottomSheetState();
}

class _EventDetailsBottomSheetState extends State<EventDetailsBottomSheet> {
  @override
  Widget build(BuildContext context) {
    final isFull =
        widget.event.currentParticipants >= widget.event.maxParticipants;
    final isFree = widget.event.tournament_amount == 0;
    final DateTime eventDate = DateTime.parse(widget.event.date);
    final now = DateTime.now();
    final isUpcoming = eventDate.isAfter(now);

    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with close button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Event Details',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.grey[800],
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Event Image
              if (widget.event.thumbnail.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(
                    widget.event.thumbnail,
                    width: double.infinity,
                    height: 200,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return _buildPlaceholderImage();
                    },
                  ),
                )
              else
                _buildPlaceholderImage(),

              const SizedBox(height: 20),

              // Event Title with Team Badge
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.event.title,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (widget.event.hasTeams)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.blue.shade600,
                            Colors.purple.shade600,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'SQUAD EVENT',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 8),

              // Team Information if joined
              if (widget.hasJoined && widget.teamInfo != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.green.shade900.withOpacity(0.3),
                        Colors.teal.shade900.withOpacity(0.3),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.green.withOpacity(0.4),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.group,
                              color: Colors.green.shade400,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Your Squad',
                                  style: GoogleFonts.poppins(
                                    color: Colors.green.shade400,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  widget.teamInfo!['teamName'] ??
                                      'No Team Name',
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              widget.teamInfo!['teamCode'] ?? 'TEAM',
                              style: GoogleFonts.poppins(
                                color: Colors.green.shade400,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (widget.teamInfo!['isCaptain'] == true)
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
                  ),
                ),

              // Event Details Grid
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[800],
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    _buildDetailRow(
                      Icons.person_outline,
                      'Organizer',
                      widget.event.organizer,
                    ),
                    const SizedBox(height: 12),
                    _buildDetailRow(Icons.category, 'Type', widget.event.type),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      Icons.calendar_today,
                      'Date',
                      '${eventDate.day}/${eventDate.month}/${eventDate.year}',
                    ),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      Icons.people,
                      'Participants',
                      '${widget.event.currentParticipants}/${widget.event.maxParticipants}',
                    ),
                    if (widget.event.hasTeams)
                      Column(
                        children: [
                          const SizedBox(height: 12),
                          _buildDetailRow(
                            Icons.groups,
                            'Format',
                            'Squad Tournament • 4 players per team',
                          ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      Icons.emoji_events,
                      'Prize Pool',
                      'KSh ${widget.event.prizePool}',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Team Info Box (if squad event)
              if (widget.event.hasTeams && !widget.hasJoined)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.blue.withOpacity(0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.group,
                              color: Colors.blue.shade400,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Squad Tournament',
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'This is a squad tournament with 25 pre-formed teams. After joining, you\'ll be able to select from available squads with unique names and team codes.',
                        style: GoogleFonts.poppins(
                          color: Colors.white70,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _buildTeamFeature('25 Teams', Icons.flag),
                          const SizedBox(width: 12),
                          _buildTeamFeature('4 Players', Icons.person),
                          const SizedBox(width: 12),
                          _buildTeamFeature('Unique Names', Icons.emoji_events),
                        ],
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 24),

              // Description Section
              Text(
                'Description',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[800],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  widget.event.description,
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Rules Section
              Text(
                'Rules & Guidelines',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[800],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  widget.event.rules,
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // Join Button Section
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[900],
                  border: Border(
                    top: BorderSide(color: Colors.white.withOpacity(0.1)),
                    bottom: BorderSide(color: Colors.white.withOpacity(0.1)),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Entry Fee',
                            style: GoogleFonts.poppins(
                              color: Colors.white54,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            isFree
                                ? 'FREE'
                                : 'KSh ${widget.event.tournament_amount.toInt()}',
                            style: GoogleFonts.poppins(
                              color: isFree ? Colors.green : Colors.orange,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: ElevatedButton(
                        onPressed: isFull || !isUpcoming || widget.hasJoined
                            ? null
                            : widget.onJoin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: widget.hasJoined
                              ? Colors.grey[700]
                              : isFree
                              ? Colors.green
                              : Colors.orange,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          elevation: 4,
                          shadowColor: widget.hasJoined
                              ? Colors.transparent
                              : isFree
                              ? Colors.green.withOpacity(0.3)
                              : Colors.orange.withOpacity(0.3),
                        ),
                        child: Text(
                          widget.hasJoined
                              ? 'ALREADY JOINED'
                              : isFull
                              ? 'EVENT FULL'
                              : !isUpcoming
                              ? 'EVENT ENDED'
                              : 'JOIN EVENT',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Additional Info for Team Events
              if (widget.event.hasTeams && !widget.hasJoined)
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(top: 16),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.blue.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info, color: Colors.blue.shade400, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'You\'ll be able to select your squad after joining. Teams are automatically created with unique names and codes.',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 12,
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
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.white54, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 4),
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
        ),
      ],
    );
  }

  Widget _buildTeamFeature(String text, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.blue.withOpacity(0.2),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.blue.shade400, size: 14),
            const SizedBox(width: 6),
            Text(
              text,
              style: GoogleFonts.poppins(color: Colors.white, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      width: double.infinity,
      height: 200,
      decoration: BoxDecoration(
        color: Colors.grey[800],
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.emoji_events, size: 60, color: Colors.grey[600]),
          const SizedBox(height: 12),
          Text(
            'Event Image',
            style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class EventsPage extends StatefulWidget {
  final List<Event> events;
  final String username;
  final String userId;

  const EventsPage({
    super.key,
    required this.events,
    required this.username,
    required this.userId,
  });

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  List<Event> _filteredEvents = [];
  String _selectedFilter = 'all';
  Map<String, bool> _userJoinedEvents = {};
  Map<String, Map<String, dynamic>> _userTeamInfo = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _filteredEvents = widget.events;
    _checkUserJoinedEvents().then((_) {
      setState(() {
        _isLoading = false;
      });
    });
  }

  Future<void> _checkUserJoinedEvents() async {
    try {
      for (var event in widget.events) {
        // Check if user is registered for the event
        final participantSnapshot = await _database
            .child('event_participants')
            .child(event.id)
            .child(widget.userId)
            .get();

        if (participantSnapshot.exists) {
          final participantData = Map<String, dynamic>.from(
            participantSnapshot.value as Map<dynamic, dynamic>,
          );

          setState(() {
            _userJoinedEvents[event.id] = true;
            _userTeamInfo[event.id] = {
              'teamId': participantData['teamId'],
              'teamName': participantData['teamName'],
              'teamCode': participantData['teamCode'],
              'isCaptain': participantData['isCaptain'] ?? false,
              'status': participantData['status'],
              'teamNumber': participantData['teamNumber'],
            };
          });
        }
      }
    } catch (e) {
      print('Error checking joined events: $e');
    }
  }

  void _filterEvents(String filter) {
    setState(() {
      _selectedFilter = filter;
      switch (filter) {
        case 'upcoming':
          _filteredEvents = widget.events.where((event) {
            final eventDate = DateTime.parse(event.date);
            return eventDate.isAfter(DateTime.now());
          }).toList();
          break;
        case 'featured':
          _filteredEvents = widget.events
              .where((event) => event.isFeatured)
              .toList();
          break;
        case 'free':
          _filteredEvents = widget.events
              .where((event) => event.tournament_amount == 0)
              .toList();
          break;
        case 'team':
          _filteredEvents = widget.events
              .where((event) => event.hasTeams)
              .toList();
          break;
        default:
          _filteredEvents = widget.events;
      }
      _filteredEvents.sort(
        (a, b) => DateTime.parse(b.date).compareTo(DateTime.parse(a.date)),
      );
    });
  }

  Future<void> _joinEvent(Event event) async {
    // Check if user has already joined this event
    final hasJoined = _userJoinedEvents[event.id] ?? false;
    if (hasJoined) {
      _showSnackBar('You have already joined this event!', isError: true);
      return;
    }

    // Check if event is full
    if (event.currentParticipants >= event.maxParticipants) {
      _showSnackBar('This event is already full!', isError: true);
      return;
    }

    // Navigate to TeamSelectionPage FIRST for ALL events
    final teamSelectionResult = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TeamSelectionPage(
          eventId: event.id,
          eventTitle: event.title,
          userId: widget.userId,
          username: widget.username,
          entryFee: event.tournament_amount,
          isPaidEvent: event.tournament_amount > 0,
        ),
      ),
    );

    if (teamSelectionResult != null && teamSelectionResult['success'] == true) {
      final selectedTeamId = teamSelectionResult['teamId'];

      if (event.tournament_amount > 0) {
        // Paid event - navigate to payment with selected team
        await _initiateMpesaPayment(event, selectedTeamId);
      } else {
        // Free event - show success message
        _showSnackBar('Successfully joined ${event.title}!', isError: false);

        // Update local state
        setState(() {
          _userJoinedEvents[event.id] = true;
        });
        await _checkUserJoinedEvents(); // Refresh team info
      }
    }
  }

  Future<void> _initiateMpesaPayment(
    Event event,
    String? selectedTeamId,
  ) async {
    try {
      // Navigate to M-Pesa payment page
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => mpesa_page.MpesaPaymentPage(
            event: event,
            userId: widget.userId,
            username: widget.username,
            selectedTeam: selectedTeamId,
          ),
        ),
      );

      if (result == true) {
        // Payment successful, update local state
        setState(() {
          _userJoinedEvents[event.id] = true;
        });

        // Refresh joined events
        await _checkUserJoinedEvents();

        _showSnackBar('Successfully joined ${event.title}!', isError: false);
      }
    } catch (e) {
      _showSnackBar('Error processing payment: $e', isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error : Icons.check_circle,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: GoogleFonts.poppins())),
          ],
        ),
        backgroundColor: isError ? Colors.red.shade600 : Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showEventDetails(Event event) {
    final hasJoined = _userJoinedEvents[event.id] ?? false;
    final teamInfo = _userTeamInfo[event.id];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => EventDetailsBottomSheet(
        event: event,
        userId: widget.userId,
        username: widget.username,
        onJoin: () => _joinEvent(event),
        hasJoined: hasJoined,
        teamInfo: teamInfo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[900],
      appBar: AppBar(
        backgroundColor: Colors.grey[900],
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'All Events',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.search, color: Colors.white, size: 20),
            ),
            onPressed: () {
              // Implement search functionality
            },
          ),
        ],
      ),
      body: _isLoading ? _buildLoadingState() : _buildContent(),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 60,
            height: 60,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: Colors.orange.shade400,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Loading Events...',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Fetching tournament details',
            style: GoogleFonts.poppins(color: Colors.white54, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return Column(
      children: [
        // Filter Chips
        _buildFilterSection(),

        // Events List
        Expanded(
          child: _filteredEvents.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: () async {
                    await _checkUserJoinedEvents();
                  },
                  backgroundColor: Colors.grey[900],
                  color: Colors.orange,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredEvents.length,
                    itemBuilder: (context, index) {
                      return _buildEventListItem(_filteredEvents[index]);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildFilterSection() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildFilterChip('All', 'all', Icons.all_inclusive),
            const SizedBox(width: 8),
            _buildFilterChip('Upcoming', 'upcoming', Icons.upcoming),
            const SizedBox(width: 8),
            _buildFilterChip('Featured', 'featured', Icons.star),
            const SizedBox(width: 8),
            _buildFilterChip('Free', 'free', Icons.money_off),
            const SizedBox(width: 8),
            _buildFilterChip('Squads', 'team', Icons.groups),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, String value, IconData icon) {
    final isSelected = _selectedFilter == value;

    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: isSelected ? Colors.white : Colors.white70,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.poppins(
              color: isSelected ? Colors.white : Colors.white70,
              fontWeight: FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ],
      ),
      selected: isSelected,
      onSelected: (selected) => _filterEvents(value),
      backgroundColor: Colors.grey[800],
      selectedColor: Colors.orange.shade600,
      checkmarkColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      side: BorderSide(
        color: isSelected ? Colors.orange.shade400 : Colors.grey[700]!,
        width: 1,
      ),
    );
  }

  Widget _buildEventListItem(Event event) {
    final isFull = event.currentParticipants >= event.maxParticipants;
    final isFree = event.tournament_amount == 0;
    final DateTime eventDate = DateTime.parse(event.date);
    final now = DateTime.now();
    final isUpcoming = eventDate.isAfter(now);
    final hasJoined = _userJoinedEvents[event.id] ?? false;
    final teamInfo = _userTeamInfo[event.id];

    // Get screen dimensions for responsive design
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final bool isSmallScreen = screenWidth < 360;
    final bool isLargeScreen = screenWidth > 600;

    return GestureDetector(
      onTap: () => _showEventDetails(event),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        constraints: BoxConstraints(
          minHeight: screenHeight * 0.18, // Responsive minimum height
          maxHeight: screenHeight * 0.25, // Responsive maximum height
        ),
        decoration: BoxDecoration(
          color: Colors.grey[850],
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
          border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Team Badge at top if joined
            if (hasJoined && teamInfo != null)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isSmallScreen ? 12 : 16,
                  vertical: isSmallScreen ? 8 : 10,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.green.shade900.withOpacity(0.3),
                      Colors.teal.shade900.withOpacity(0.3),
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.group,
                      color: Colors.green.shade400,
                      size: isSmallScreen ? 14 : 16,
                    ),
                    SizedBox(width: isSmallScreen ? 6 : 8),
                    Expanded(
                      child: Text(
                        teamInfo['teamName'] ??
                            'Team ${teamInfo['teamNumber'] ?? 'Your Team'}',
                        style: GoogleFonts.poppins(
                          color: Colors.green.shade400,
                          fontSize: isSmallScreen ? 10 : 12,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isSmallScreen ? 6 : 8,
                        vertical: isSmallScreen ? 3 : 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        teamInfo['teamCode'] ?? 'TEAM',
                        style: GoogleFonts.poppins(
                          color: Colors.green.shade400,
                          fontSize: isSmallScreen ? 9 : 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Event Image
                  Flexible(
                    flex: isLargeScreen ? 2 : 3,
                    child: Container(
                      width: double.infinity,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        image: event.thumbnail.isNotEmpty
                            ? DecorationImage(
                                image: NetworkImage(event.thumbnail),
                                fit: BoxFit.cover,
                              )
                            : null,
                        color: event.thumbnail.isEmpty
                            ? Colors.grey[800]
                            : null,
                      ),
                      child: event.thumbnail.isEmpty
                          ? Center(
                              child: Icon(
                                Icons.emoji_events,
                                size: isLargeScreen ? 40 : 30,
                                color: Colors.grey[600],
                              ),
                            )
                          : null,
                    ),
                  ),

                  // Event Details
                  Expanded(
                    flex: isLargeScreen ? 8 : 7,
                    child: Padding(
                      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Event Title and Status
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      event.title,
                                      style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontSize: isSmallScreen
                                            ? 14
                                            : isLargeScreen
                                            ? 18
                                            : 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  SizedBox(width: isSmallScreen ? 4 : 8),
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isSmallScreen ? 6 : 8,
                                      vertical: isSmallScreen ? 3 : 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isUpcoming
                                          ? Colors.green.withOpacity(0.2)
                                          : Colors.red.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      isUpcoming ? 'Live' : 'Ended',
                                      style: GoogleFonts.poppins(
                                        color: isUpcoming
                                            ? Colors.green
                                            : Colors.red,
                                        fontSize: isSmallScreen ? 9 : 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: isSmallScreen ? 6 : 12),
                            ],
                          ),

                          // Event Details
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today,
                                    color: Colors.white54,
                                    size: isSmallScreen ? 12 : 14,
                                  ),
                                  SizedBox(width: isSmallScreen ? 4 : 6),
                                  Flexible(
                                    child: Text(
                                      '${eventDate.day}/${eventDate.month}/${eventDate.year}',
                                      style: GoogleFonts.poppins(
                                        color: Colors.white54,
                                        fontSize: isSmallScreen ? 10 : 12,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: isSmallScreen ? 4 : 6),
                              Row(
                                children: [
                                  Icon(
                                    Icons.people,
                                    color: Colors.white54,
                                    size: isSmallScreen ? 12 : 14,
                                  ),
                                  SizedBox(width: isSmallScreen ? 4 : 6),
                                  Text(
                                    '${event.currentParticipants}/${event.maxParticipants}',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white54,
                                      fontSize: isSmallScreen ? 10 : 12,
                                    ),
                                  ),
                                  if (event.hasTeams)
                                    Padding(
                                      padding: EdgeInsets.only(
                                        left: isSmallScreen ? 8 : 12,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.groups,
                                            color: Colors.blue,
                                            size: isSmallScreen ? 12 : 14,
                                          ),
                                          SizedBox(
                                            width: isSmallScreen ? 2 : 4,
                                          ),
                                          Text(
                                            'Squad',
                                            style: GoogleFonts.poppins(
                                              color: Colors.blue,
                                              fontSize: isSmallScreen ? 10 : 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),

                          // Price and Join Button
                          SizedBox(height: isSmallScreen ? 8 : 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Entry Fee',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white54,
                                      fontSize: isSmallScreen ? 9 : 10,
                                    ),
                                  ),
                                  SizedBox(height: isSmallScreen ? 2 : 4),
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
                                      fontSize: isSmallScreen
                                          ? 14
                                          : isLargeScreen
                                          ? 20
                                          : 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(
                                width: isSmallScreen
                                    ? 70
                                    : isLargeScreen
                                    ? 100
                                    : 80,
                                child: ElevatedButton(
                                  onPressed: isFull || !isUpcoming || hasJoined
                                      ? null
                                      : () => _showEventDetails(event),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: hasJoined
                                        ? Colors.grey[700]
                                        : isFree
                                        ? Colors.green
                                        : Colors.orange,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isSmallScreen ? 8 : 12,
                                      vertical: isSmallScreen ? 8 : 10,
                                    ),
                                    elevation: 2,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: Text(
                                    hasJoined
                                        ? 'JOINED'
                                        : isFull
                                        ? 'FULL'
                                        : !isUpcoming
                                        ? 'ENDED'
                                        : 'VIEW',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w600,
                                      fontSize: isSmallScreen ? 10 : 12,
                                    ),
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
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: Colors.grey[800],
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.orange.withOpacity(0.3),
                width: 2,
              ),
            ),
            child: Icon(
              Icons.emoji_events_outlined,
              size: 60,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'No Events Found',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Try changing your filters or check back later for new tournaments',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 14),
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () {
              _filterEvents('all');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade600,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'View All Events',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

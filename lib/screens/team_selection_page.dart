// ignore_for_file: deprecated_member_use, avoid_print, use_build_context_synchronously, unused_import

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:ozai/screens/team_manager.dart';

class Team {
  final String id;
  final String name;
  final String teamName;
  final List<Map<String, dynamic>> members;
  final int maxSlots;
  final String captain;
  final String? teamEmoji;
  final String? teamColor;
  final String? teamLogo;
  final String teamCode;

  Team({
    required this.id,
    required this.name,
    required this.teamName,
    required this.members,
    required this.maxSlots,
    required this.captain,
    this.teamLogo,
    required this.teamCode,
    this.teamEmoji,
    this.teamColor,
  });

  int get availableSlots => maxSlots - members.length;
  bool get isFull => members.length >= maxSlots;
  double get fillPercentage => members.length / maxSlots;
  String get captainName => captain.isNotEmpty ? captain : 'No Captain';
}

class TeamSelectionPage extends StatefulWidget {
  final String eventId;
  final String eventTitle;
  final String userId;
  final String username;
  final double entryFee;
  final bool isPaidEvent;
  final String? paymentTransactionId;

  const TeamSelectionPage({
    super.key,
    required this.eventId,
    required this.eventTitle,
    required this.userId,
    required this.username,
    required this.entryFee,
    required this.isPaidEvent,
    this.paymentTransactionId,
  });

  @override
  State<TeamSelectionPage> createState() => _TeamSelectionPageState();
}

class _TeamSelectionPageState extends State<TeamSelectionPage> {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  final TeamManager _teamManager = TeamManager();

  List<Team> _teams = [];
  List<Team> _availableTeams = [];
  bool _isLoading = true;
  String? _selectedTeamId;
  bool _isJoining = false;
  Map<String, bool> _userAlreadyInTeam = {};
  int _totalAvailableSlots = 0;
  String _searchQuery = '';
  Team? _userCurrentTeam;

  @override
  void initState() {
    super.initState();
    _initializeAndLoadTeams();
  }

  Future<void> _initializeAndLoadTeams() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // First, check and update existing teams with new names
      await _checkAndUpdateTeamNames();

      // Then load teams
      await _loadTeams();

      // Check user registration
      await _checkIfUserAlreadyRegistered();
    } catch (e) {
      print('Error initializing teams: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _checkAndUpdateTeamNames() async {
    try {
      // Check if teams exist
      final teamsRef = _database
          .child('tournament_teams')
          .child(widget.eventId);
      final teamsSnapshot = await teamsRef.get();

      if (teamsSnapshot.exists) {
        // Check if any team has old naming pattern by looking at first team
        final teamsMap = teamsSnapshot.value as Map<dynamic, dynamic>;
        if (teamsMap.isNotEmpty) {
          final firstTeamId = teamsMap.keys.first;
          final firstTeamData = teamsMap[firstTeamId] as Map<dynamic, dynamic>;
          final teamName = firstTeamData['teamName']?.toString() ?? '';

          // If team name doesn't contain our new emoji format, update all teams
          if (!teamName.contains('🐀') &&
              !teamName.contains('🦮') &&
              !teamName.contains('👑')) {
            await _updateAllTeamNames();
          }
        }
      }
    } catch (e) {
      print('Error checking team names: $e');
    }
  }

  Future<void> _updateAllTeamNames() async {
    try {
      final teamsRef = _database
          .child('tournament_teams')
          .child(widget.eventId);
      final teamsSnapshot = await teamsRef.get();

      if (teamsSnapshot.exists) {
        final teamsMap = teamsSnapshot.value as Map<dynamic, dynamic>;

        for (var entry in teamsMap.entries) {
          final teamId = entry.key.toString();
          final match = RegExp(r'team_(\d+)').firstMatch(teamId);

          if (match != null) {
            final index = int.parse(match.group(1)!);

            await teamsRef.child(teamId).update({
              'teamName': _generateTeamName(index),
              'teamEmoji': _getTeamEmoji(index),
              'teamColor': _getTeamColor(index),
              'updatedAt': DateTime.now().toIso8601String(),
            });
          }
        }
      }
    } catch (e) {
      print('Error updating team names: $e');
    }
  }

  Future<void> _loadTeams() async {
    try {
      // Create initial teams if they don't exist
      await _teamManager.createEventTeams(widget.eventId, widget.eventTitle);

      // Load teams from Firebase
      final teamsSnapshot = await _database
          .child('tournament_teams')
          .child(widget.eventId)
          .get();

      final List<Team> teams = [];

      if (teamsSnapshot.exists) {
        final teamsMap = teamsSnapshot.value as Map<dynamic, dynamic>;

        teamsMap.forEach((teamId, teamData) {
          final data = Map<String, dynamic>.from(
            teamData as Map<dynamic, dynamic>,
          );
          final members = List<Map<String, dynamic>>.from(
            data['members'] ?? [],
          );

          teams.add(
            Team(
              id: teamId.toString(),
              name:
                  data['teamName'] ??
                  'Team ${teamId.toString().substring(0, 4)}',
              teamName:
                  data['teamName'] ??
                  'Team ${teamId.toString().substring(0, 4)}',
              members: members,
              maxSlots: (data['maxSlots'] ?? 4) as int,
              captain: data['captain'] ?? '',
              teamLogo: data['teamLogo'],
              teamCode:
                  data['teamCode'] ??
                  teamId.toString().replaceAll('team_', '').toUpperCase(),
              teamEmoji: data['teamEmoji'],
              teamColor: data['teamColor'],
            ),
          );
        });
      }

      // Check if user is already in a team
      Team? userTeam;
      for (var team in teams) {
        for (var member in team.members) {
          if (member['userId'] == widget.userId) {
            userTeam = team;
            break;
          }
        }
        if (userTeam != null) break;
      }

      // Filter available teams (teams that are not full)
      final List<Team> availableTeams = [];
      int totalSlots = 0;

      for (var team in teams) {
        // A team is available if:
        // 1. It's not full (members < maxSlots)
        // 2. AND user is not already in this team (unless they want to switch)
        final bool userInThisTeam = team.members.any((member) => 
            member['userId'] == widget.userId);
        
        if (!team.isFull && !userInThisTeam) {
          availableTeams.add(team);
          totalSlots += team.availableSlots;
        }
      }

      // Sort teams by: available slots (most first), then by team code
      availableTeams.sort((a, b) {
        if (a.availableSlots != b.availableSlots) {
          return b.availableSlots.compareTo(a.availableSlots); // Most slots first
        }
        return a.teamCode.compareTo(b.teamCode);
      });

      setState(() {
        _teams = teams;
        _availableTeams = availableTeams;
        _totalAvailableSlots = totalSlots;
        _userCurrentTeam = userTeam;
      });
    } catch (e) {
      print('Error loading teams: $e');
    }
  }

  String _generateTeamName(int index) {
    final prefixes = [
      'Morio',
      'ChaliGang',
      'Manzi Crew',
      'Budaa',
      'Kali',
      'Moto',
      'Chapaa',
      'Fiti',
      'Freshi',
      'Janja',
      'Ngori',
      'Mzito',
      'Ngumu',
      'Chawa',
      'Bossi',
      'FlexGang',
      'Snipa Boyz',
      'Killa Squad',
      'Hustlers',
      'Chali',
      'kunguni',
      'mende',
      'chanji',
      'darkness',
    ];

    final suffixes = [
      'Warriors',
      'crew',
      'queens',
      'Killers',
      'Savages',
      'Force',
      'Squad',
      'Gang',
      'Crew',
      'Unit',
      'Clan',
      'Empire',
      'Kings',
      'Bosses',
      'Hustlers',
      'Snipers',
      'Raiders',
      'Strikers',
      'Hunters',
      'Riders',
      'Soldiers',
      'Titans',
      'Phantoms',
      'Vipers',
      'Wolves',
      'Wolfpack',
    ];

    final emojis = [
      '1🐀',
      '2🦮',
      '3 👑',
      '4 😘',
      '5 😃',
      '6 🤣',
      '7 😊',
      '8 😎',
      '9 🥲',
      '10 🤩',
      '11 🤗',
      '12 ☺️',
      '13 😚',
      '14 👊',
      '15 ☠️',
      '16 👻',
      '17 🦅',
      '18 🐺',
      '19 🦁',
      '20 🐉',
      '21 ⚓',
      '22 🎖️',
      '23 🏆',
      '24 ⭐',
      '25 🌟',
      '26 💫',
    ];

    final prefix = prefixes[(index - 1) % prefixes.length];
    final suffix = suffixes[(index - 1) % suffixes.length];
    final emoji = emojis[(index - 1) % emojis.length];

    return '$emoji $prefix $suffix';
  }

  String _getTeamEmoji(int index) {
    final emojis = [
      '🔥',
      '⚡',
      '🛡️',
      '🎯',
      '💎',
      '👑',
      '⚔️',
      '🏹',
      '🪖',
      '🚀',
      '🌪️',
      '🌊',
      '🔥',
      '❄️',
      '☠️',
      '👻',
      '🦅',
      '🐺',
      '🦁',
      '🐉',
      '⚓',
      '🎖️',
      '🏆',
      '⭐',
      '🌟',
    ];

    return emojis[(index - 1) % emojis.length];
  }

  String _getTeamColor(int index) {
    final colors = [
      '#FF6B6B',
      '#4ECDC4',
      '#FFD166',
      '#06D6A0',
      '#118AB2',
      '#EF476F',
      '#FF9E6D',
      '#9B5DE5',
      '#00BBF9',
      '#00F5D4',
      '#FF97B7',
      '#9CFFCE',
      '#A663CC',
      '#B8B8FF',
      '#FFA69E',
      '#FAF3DD',
      '#C5D86D',
      '#F46036',
      '#5BC0EB',
      '#FDE74C',
      '#9BC53D',
      '#E55934',
      '#FFD23F',
      '#3A86FF',
      '#FB5607',
    ];

    return colors[(index - 1) % colors.length];
  }

  Future<void> _checkIfUserAlreadyRegistered() async {
    Map<String, bool> userInTeam = {};
    for (var team in _teams) {
      for (var member in team.members) {
        if (member['userId'] == widget.userId) {
          userInTeam[team.id] = true;
          break;
        }
      }
    }
    setState(() {
      _userAlreadyInTeam = userInTeam;
    });
  }

  Future<void> _joinTeam() async {
    if (_selectedTeamId == null) {
      _showError('Please select a team to join');
      return;
    }

    final selectedTeam = _teams.firstWhere(
      (team) => team.id == _selectedTeamId,
    );

    if (selectedTeam.isFull) {
      _showError('This team is already full');
      return;
    }

    // Check if user is already in any team
    if (_userCurrentTeam != null) {
      _showError('You are already registered in ${_userCurrentTeam!.teamName}. '
          'Please leave your current team first.');
      return;
    }

    setState(() {
      _isJoining = true;
    });

    try {
      final result = await _teamManager.joinTeam(
        eventId: widget.eventId,
        teamId: _selectedTeamId!,
        userId: widget.userId,
        username: widget.username,
        paymentId: widget.paymentTransactionId,
        entryFee: widget.entryFee,
      );

      setState(() {
        _isJoining = false;
      });

      if (result['success'] == true) {
        if (widget.isPaidEvent) {
          Navigator.pop(context, {
            'success': true,
            'teamId': _selectedTeamId,
            'teamName': selectedTeam.teamName,
            'teamCode': selectedTeam.teamCode,
          });
        } else {
          // Refresh teams to show updated member count
          await _loadTeams();
          _showSuccessDialog(selectedTeam);
        }
      } else {
        _showError(result['error'] ?? 'Failed to join team');
      }
    } catch (e) {
      print('Error joining team: $e');
      _showError('Failed to join team. Please try again.');
      setState(() {
        _isJoining = false;
      });
    }
  }

  Future<void> _leaveCurrentTeam() async {
    if (_userCurrentTeam == null) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Leave Team?',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Are you sure you want to leave ${_userCurrentTeam!.teamName}?',
          style: GoogleFonts.poppins(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              setState(() {
                _isJoining = true;
              });

              try {
                final success = await _teamManager.leaveTeam(
                  widget.eventId,
                  _userCurrentTeam!.id,
                  widget.userId,
                );

                if (success) {
                  await _loadTeams();
                  _showSuccessMessage('Left ${_userCurrentTeam!.teamName} successfully');
                } else {
                  _showError('Failed to leave team');
                }
              } catch (e) {
                _showError('Error leaving team: $e');
              } finally {
                setState(() {
                  _isJoining = false;
                });
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
            ),
            child: Text('Leave', style: GoogleFonts.poppins()),
          ),
        ],
      ),
    );
  }

  void _showSuccessDialog(Team team) {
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
              'Squad Locked In! 🎮',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.blue.shade800, Colors.purple.shade800],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  if (team.teamLogo != null)
                    CircleAvatar(
                      radius: 40,
                      backgroundImage: NetworkImage(team.teamLogo!),
                      backgroundColor: Colors.transparent,
                    )
                  else
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.blue.shade800,
                        borderRadius: BorderRadius.circular(40),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Center(
                        child: Text(
                          team.teamEmoji ?? '🏆',
                          style: const TextStyle(fontSize: 32),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    team.teamName,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Team Code: ${team.teamCode}',
                    style: GoogleFonts.poppins(
                      color: Colors.orange.shade400,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withOpacity(0.3)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.group, color: Colors.green.shade400),
                      const SizedBox(width: 8),
                      Text(
                        'Squad Status',
                        style: GoogleFonts.poppins(
                          color: Colors.green.shade400,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildPlayerIndicator(1, team.members.length >= 1),
                      const SizedBox(width: 8),
                      _buildPlayerIndicator(2, team.members.length >= 2),
                      const SizedBox(width: 8),
                      _buildPlayerIndicator(3, team.members.length >= 3),
                      const SizedBox(width: 8),
                      _buildPlayerIndicator(4, team.members.length >= 4),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${team.members.length}/4 Players',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (team.members.length == 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'You\'re the Captain!',
                        style: GoogleFonts.poppins(
                          color: Colors.orange.shade400,
                          fontSize: 14,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info, color: Colors.blue.shade400, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tournament details and schedule will be sent to your email and in-app notifications.',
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
              elevation: 4,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Ready for Battle',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward, size: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerIndicator(int playerNumber, bool isFilled) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: isFilled ? Colors.green.shade600 : Colors.grey.shade800,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isFilled ? Colors.green.shade400 : Colors.grey.shade600,
          width: 2,
        ),
      ),
      child: Center(
        child: Text(
          'P$playerNumber',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.error, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: GoogleFonts.poppins())),
          ],
        ),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: GoogleFonts.poppins())),
          ],
        ),
        backgroundColor: Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  List<Team> _getFilteredTeams() {
    if (_searchQuery.isEmpty) {
      return _availableTeams;
    }

    return _availableTeams.where((team) {
      return team.teamName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          team.teamCode.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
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
          'Choose Your Squad',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.refresh, color: Colors.white, size: 20),
            ),
            onPressed: _initializeAndLoadTeams,
          ),
        ],
      ),
      body: _isLoading ? _buildLoading() : _buildContent(),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 80,
            height: 80,
            child: CircularProgressIndicator(
              strokeWidth: 4,
              color: Colors.orange.shade400,
              backgroundColor: Colors.orange.shade100.withOpacity(0.2),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Preparing Battlefield...',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Loading squads and available slots',
            style: GoogleFonts.poppins(color: Colors.white54, fontSize: 14),
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.orange.withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer, color: Colors.orange.shade400, size: 16),
                const SizedBox(width: 8),
                Text(
                  'This may take a moment',
                  style: GoogleFonts.poppins(
                    color: Colors.orange.shade400,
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

  Widget _buildContent() {
    final filteredTeams = _getFilteredTeams();

    return Column(
      children: [
        // Tournament Header
        _buildTournamentHeader(),

        // Current Team Banner (if user is already in a team)
        if (_userCurrentTeam != null) _buildCurrentTeamBanner(),

        // Search Bar
        _buildSearchBar(),

        // Teams Status Bar
        _buildStatusBar(),

        // Teams Grid
        Expanded(
          child: filteredTeams.isEmpty
              ? _buildNoTeamsAvailable()
              : _buildTeamsGrid(filteredTeams),
        ),

        // Join/Leave Button
        _buildActionButton(),
      ],
    );
  }

  Widget _buildTournamentHeader() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.blue.shade900.withOpacity(0.9),
            Colors.purple.shade900.withOpacity(0.9),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.eventTitle,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.person, color: Colors.white70, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          widget.username,
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  icon: Icons.groups,
                  value: '25',
                  label: 'Total Teams',
                  color: Colors.blue.shade300,
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: Colors.white.withOpacity(0.2),
              ),
              Expanded(
                child: _buildStatItem(
                  icon: Icons.person,
                  value: '4',
                  label: 'Per Team',
                  color: Colors.green.shade300,
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: Colors.white.withOpacity(0.2),
              ),
              Expanded(
                child: _buildStatItem(
                  icon: Icons.people_alt,
                  value: _userCurrentTeam != null ? 'Joined' : 'Open',
                  label: 'Your Status',
                  color: _userCurrentTeam != null ? Colors.green : Colors.orange,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTeamBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green.shade800, Colors.teal.shade800],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.shade400, width: 1),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.group, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your Current Squad',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
                Text(
                  _userCurrentTeam!.teamName,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${_userCurrentTeam!.members.length}/4 Players • Code: ${_userCurrentTeam!.teamCode}',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: _leaveCurrentTeam,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child: Text(
              'Leave',
              style: GoogleFonts.poppins(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Text(
                value,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.poppins(color: Colors.white70, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.grey[800],
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.grey[700]!),
        ),
        child: Row(
          children: [
            Icon(Icons.search, color: Colors.grey[500]),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
                style: GoogleFonts.poppins(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search teams by name or code...',
                  hintStyle: GoogleFonts.poppins(color: Colors.grey[500]),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            if (_searchQuery.isNotEmpty)
              IconButton(
                icon: Icon(Icons.close, color: Colors.grey[500], size: 20),
                onPressed: () {
                  setState(() {
                    _searchQuery = '';
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${_availableTeams.length} Teams Available',
                  style: GoogleFonts.poppins(
                    color: Colors.green.shade400,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$_totalAvailableSlots Slots Open',
                  style: GoogleFonts.poppins(
                    color: Colors.blue.shade400,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          if (_userCurrentTeam != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    'Already Joined',
                    style: GoogleFonts.poppins(
                      color: Colors.green.shade400,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTeamsGrid(List<Team> teams) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.85,
      ),
      itemCount: teams.length,
      itemBuilder: (context, index) {
        return _buildTeamCard(teams[index]);
      },
    );
  }

  Widget _buildTeamCard(Team team) {
    final isSelected = _selectedTeamId == team.id;
    
    // Handle null teamColor with a default color
    Color cardColor;
    if (team.teamColor != null && team.teamColor!.isNotEmpty) {
      try {
        cardColor = Color(int.parse(team.teamColor!.replaceAll('#', '0xFF')));
      } catch (e) {
        cardColor = Colors.blue; // Default color if parsing fails
      }
    } else {
      cardColor = Colors.blue; // Default color if null or empty
    }

    return GestureDetector(
      onTap: team.isFull || _userCurrentTeam != null
          ? null
          : () {
              setState(() {
                _selectedTeamId = isSelected ? null : team.id;
              });
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  colors: [
                    cardColor.withOpacity(0.9),
                    cardColor.withOpacity(0.7),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : LinearGradient(
                  colors: [Colors.grey[800]!, Colors.grey[900]!],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? cardColor.withOpacity(0.4)
                  : Colors.black.withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 6),
            ),
          ],
          border: Border.all(
            color: isSelected ? cardColor : Colors.white.withOpacity(0.1),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Stack(
          children: [
            // Team Code Badge
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white
                      : Colors.black.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  team.teamCode,
                  style: GoogleFonts.poppins(
                    color: isSelected ? cardColor : Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),

            // Selection Checkmark
            if (isSelected)
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: cardColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.check, color: Colors.white, size: 14),
                ),
              ),

            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Team Emoji/Logo
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.2),
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      team.teamEmoji ?? '🏆', // Fallback emoji if null
                      style: const TextStyle(fontSize: 28),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Team Name
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    team.teamName,
                    style: GoogleFonts.poppins(
                      color: isSelected ? Colors.white : Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 12),

                // Captain - Add null check
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    '👑 ${team.captainName}',
                    style: GoogleFonts.poppins(
                      color: isSelected ? Colors.white70 : Colors.white54,
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 12),

                // Slot Progress
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: team.fillPercentage,
                      backgroundColor: Colors.grey[700],
                      valueColor: AlwaysStoppedAnimation<Color>(
                        team.availableSlots > 0
                            ? Colors.green.shade400
                            : Colors.red.shade400,
                      ),
                      minHeight: 6,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Slot Info
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.person,
                      size: 12,
                      color: team.availableSlots > 0
                          ? Colors.green.shade400
                          : Colors.red.shade400,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${team.members.length}/4',
                      style: GoogleFonts.poppins(
                        color: team.availableSlots > 0
                            ? Colors.green.shade400
                            : Colors.red.shade400,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: team.availableSlots > 0
                            ? Colors.green.withOpacity(0.2)
                            : Colors.red.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        team.availableSlots > 0
                            ? '${team.availableSlots} slot${team.availableSlots > 1 ? 's' : ''}'
                            : 'FULL',
                        style: GoogleFonts.poppins(
                          color: team.availableSlots > 0
                              ? Colors.green.shade400
                              : Colors.red.shade400,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoTeamsAvailable() {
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
                color: Colors.grey[800],
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.orange.withOpacity(0.3),
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.group_off_rounded,
                size: 60,
                color: Colors.orange,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              _userCurrentTeam != null 
                ? 'Already in a Squad! ⚔️' 
                : 'Battlefield Full! ⚔️',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                _userCurrentTeam != null
                  ? 'You\'re already registered in ${_userCurrentTeam!.teamName}. Leave your current team to join another.'
                  : 'No teams are currently available to join.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _userCurrentTeam != null 
                  ? Colors.blue.withOpacity(0.1)
                  : Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _userCurrentTeam != null 
                  ? Colors.blue.withOpacity(0.3)
                  : Colors.red.withOpacity(0.3)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.info, 
                        color: _userCurrentTeam != null 
                          ? Colors.blue.shade400 
                          : Colors.red.shade400),
                      const SizedBox(width: 8),
                      Text(
                        _userCurrentTeam != null 
                          ? 'Current Registration' 
                          : 'Tournament Status',
                        style: GoogleFonts.poppins(
                          color: _userCurrentTeam != null 
                            ? Colors.blue.shade400 
                            : Colors.red.shade400,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _userCurrentTeam != null
                      ? '• You\'re in ${_userCurrentTeam!.teamName}\n• Team Code: ${_userCurrentTeam!.teamCode}\n• ${_userCurrentTeam!.members.length}/4 players\n• Leave team to join another'
                      : '• All 100 player slots are filled\n• Waiting list may be available\n• Check back for future tournaments',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Back to Events'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        border: Border(top: BorderSide(color: Colors.white.withOpacity(0.1))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        children: [
          if (_selectedTeamId != null && _userCurrentTeam == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.group, color: Colors.orange.shade400, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    'Selected: ${_teams.firstWhere((t) => t.id == _selectedTeamId).teamName}',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: _userCurrentTeam != null
                ? ElevatedButton.icon(
                    onPressed: _isJoining ? null : _leaveCurrentTeam,
                    icon: _isJoining
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(Icons.exit_to_app),
                    label: Text(
                      _isJoining
                          ? 'Processing...'
                          : 'Leave Current Team',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      elevation: 4,
                      shadowColor: Colors.red.withOpacity(0.3),
                    ),
                  )
                : ElevatedButton.icon(
                    onPressed: _selectedTeamId == null || _isJoining
                        ? null
                        : _joinTeam,
                    icon: _isJoining
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(widget.isPaidEvent ? Icons.payment : Icons.group_add),
                    label: Text(
                      _isJoining
                          ? 'Processing...'
                          : widget.isPaidEvent
                          ? 'Proceed to Payment'
                          : 'Join Selected Team',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _selectedTeamId == null
                          ? Colors.grey[700]
                          : Colors.orange.shade600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      elevation: 4,
                      shadowColor: Colors.orange.withOpacity(0.3),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
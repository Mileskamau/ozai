// ignore_for_file: unused_local_variable

import 'package:firebase_database/firebase_database.dart';

class TeamManager {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  // Version constant - increment when changing team generation logic
  static const String TEAM_GENERATION_VERSION = '2.0';

  // Create initial teams for an event
  Future<void> createEventTeams(String eventId, String eventTitle) async {
    final teamsRef = _database.child('tournament_teams').child(eventId);
    final teamsSnapshot = await teamsRef.get();

    if (!teamsSnapshot.exists || teamsSnapshot.value == null) {
      // Create 25 teams
      final List<Map<String, dynamic>> teamsData = [];

      for (int i = 1; i <= 25; i++) {
        final teamCode = 'T${i.toString().padLeft(3, '0')}';
        final teamName = _generateTeamName(i);
        final teamEmoji = _getTeamEmoji(i);
        final teamColor = _getTeamColor(i);

        teamsData.add({
          'teamName': teamName,
          'teamCode': teamCode,
          'members': [],
          'maxSlots': 4,
          'captain': '',
          'teamEmoji': teamEmoji,
          'teamColor': teamColor,
          'eventId': eventId,
          'eventTitle': eventTitle,
          'createdAt': DateTime.now().toIso8601String(),
          'status': 'active',
        });
      }

      // Create teams in Firebase
      for (int i = 0; i < teamsData.length; i++) {
        final teamId = 'team_${(i + 1).toString().padLeft(3, '0')}';
        await teamsRef.child(teamId).set(teamsData[i]);
      }
    }
  }

  // Update existing teams with new names
  Future<void> updateExistingTeams(String eventId) async {
    try {
      final teamsRef = _database.child('tournament_teams').child(eventId);
      final teamsSnapshot = await teamsRef.get();

      if (teamsSnapshot.exists) {
        final teamsMap = teamsSnapshot.value as Map<dynamic, dynamic>;

        for (var entry in teamsMap.entries) {
          final teamId = entry.key.toString();
          final teamData = entry.value as Map<dynamic, dynamic>;

          // Extract team number from ID (e.g., team_001 -> 1)
          final match = RegExp(r'team_(\d+)').firstMatch(teamId);
          if (match != null) {
            final index = int.parse(match.group(1)!);

            // Update with new team name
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

  // Join a team
  Future<Map<String, dynamic>> joinTeam({
    required String eventId,
    required String teamId,
    required String userId,
    required String username,
    required String? paymentId,
    required double entryFee,
  }) async {
    try {
      // Check if team exists and has space
      final teamRef = _database
          .child('tournament_teams')
          .child(eventId)
          .child(teamId);
      final teamSnapshot = await teamRef.get();

      if (!teamSnapshot.exists) {
        throw Exception('Team not found');
      }

      final teamData = Map<String, dynamic>.from(
        teamSnapshot.value as Map<dynamic, dynamic>,
      );

      final members = List<Map<String, dynamic>>.from(
        teamData['members'] ?? [],
      );

      // Check if team is full
      if (members.length >= (teamData['maxSlots'] ?? 4)) {
        throw Exception('Team is full');
      }

      // Check if user is already in a team for this event
      final userTeams = await getTeamsForUser(eventId, userId);
      if (userTeams.isNotEmpty) {
        throw Exception('You are already in a team for this event');
      }

      // Add user to team
      final newMember = {
        'userId': userId,
        'username': username,
        'joinedAt': DateTime.now().toIso8601String(),
        'avatar':
            'https://ui-avatars.com/api/?name=$username&background=random',
        'isCaptain': members.isEmpty,
      };

      members.add(newMember);

      // Update team in Firebase
      await teamRef.update({
        'members': members,
        'updatedAt': DateTime.now().toIso8601String(),
      });

      // If user is first member, make them captain
      if (members.length == 1) {
        await teamRef.update({'captain': username});
      }

      // Register user as event participant
      await _database
          .child('event_participants')
          .child(eventId)
          .child(userId)
          .set({
            'joinedAt': DateTime.now().toIso8601String(),
            'username': username,
            'teamId': teamId,
            'teamName': teamData['teamName'],
            'teamCode': teamData['teamCode'],
            'paymentId': paymentId,
            'entryFee': entryFee,
            'status': 'confirmed',
            'teamMembers': members.length,
            'position': members.length, // Position in team
          });

      // Update event participant count
      final eventRef = _database.child('events').child(eventId);
      final eventSnapshot = await eventRef.get();

      if (eventSnapshot.exists) {
        final eventData = Map<String, dynamic>.from(
          eventSnapshot.value as Map<dynamic, dynamic>,
        );

        final currentCount = (eventData['currentParticipants'] ?? 0) as int;
        await eventRef.update({'currentParticipants': currentCount + 1});
      }

      return {
        'success': true,
        'teamName': teamData['teamName'],
        'teamCode': teamData['teamCode'],
        'position': members.length,
        'isCaptain': members.length == 1,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // Get all teams for an event
  Future<List<Map<String, dynamic>>> getEventTeams(String eventId) async {
    final teamsRef = _database.child('tournament_teams').child(eventId);
    final teamsSnapshot = await teamsRef.get();

    final List<Map<String, dynamic>> teams = [];

    if (teamsSnapshot.exists) {
      final teamsMap = teamsSnapshot.value as Map<dynamic, dynamic>;

      teamsMap.forEach((teamId, teamData) {
        final data = Map<String, dynamic>.from(
          teamData as Map<dynamic, dynamic>,
        );
        data['id'] = teamId;
        teams.add(data);
      });
    }

    return teams;
  }

  // Get available teams (not full)
  Future<List<Map<String, dynamic>>> getAvailableTeams(String eventId) async {
    final allTeams = await getEventTeams(eventId);
    return allTeams.where((team) {
      final members = List<Map<String, dynamic>>.from(team['members'] ?? []);
      final maxSlots = team['maxSlots'] ?? 4;
      return members.length < maxSlots;
    }).toList();
  }

  // Get teams for a specific user
  Future<List<Map<String, dynamic>>> getTeamsForUser(
    String eventId,
    String userId,
  ) async {
    final allTeams = await getEventTeams(eventId);
    return allTeams.where((team) {
      final members = List<Map<String, dynamic>>.from(team['members'] ?? []);
      return members.any((member) => member['userId'] == userId);
    }).toList();
  }

  // Get total available slots
  Future<int> getTotalAvailableSlots(String eventId) async {
    final availableTeams = await getAvailableTeams(eventId);
    int totalSlots = 0;

    for (var team in availableTeams) {
      final members = List<Map<String, dynamic>>.from(team['members'] ?? []);
      final maxSlots = int.tryParse((team['maxSlots'] ?? 4).toString()) ?? 4;
      totalSlots += maxSlots - members.length;
    }

    return totalSlots;
  }

  // Get team details
  Future<Map<String, dynamic>?> getTeamDetails(
    String eventId,
    String teamId,
  ) async {
    final teamRef = _database
        .child('tournament_teams')
        .child(eventId)
        .child(teamId);
    final teamSnapshot = await teamRef.get();

    if (teamSnapshot.exists) {
      final teamData = Map<String, dynamic>.from(
        teamSnapshot.value as Map<dynamic, dynamic>,
      );
      teamData['id'] = teamId;
      return teamData;
    }

    return null;
  }

  // Check if user is already in a team
  Future<bool> isUserInTeam(String eventId, String userId) async {
    final userTeams = await getTeamsForUser(eventId, userId);
    return userTeams.isNotEmpty;
  }

  // Remove user from team
  Future<bool> leaveTeam(String eventId, String teamId, String userId) async {
    try {
      final teamRef = _database
          .child('tournament_teams')
          .child(eventId)
          .child(teamId);
      final teamSnapshot = await teamRef.get();

      if (!teamSnapshot.exists) {
        return false;
      }

      final teamData = Map<String, dynamic>.from(
        teamSnapshot.value as Map<dynamic, dynamic>,
      );

      final members = List<Map<String, dynamic>>.from(
        teamData['members'] ?? [],
      );
      final updatedMembers = members
          .where((member) => member['userId'] != userId)
          .toList();

      await teamRef.update({
        'members': updatedMembers,
        'updatedAt': DateTime.now().toIso8601String(),
      });

      // If captain left, assign new captain
      if (teamData['captain'] == userId && updatedMembers.isNotEmpty) {
        await teamRef.update({'captain': updatedMembers.first['username']});
      }

      // Remove from event participants
      await _database
          .child('event_participants')
          .child(eventId)
          .child(userId)
          .remove();

      // Update event participant count
      final eventRef = _database.child('events').child(eventId);
      final eventSnapshot = await eventRef.get();

      if (eventSnapshot.exists) {
        final eventData = Map<String, dynamic>.from(
          eventSnapshot.value as Map<dynamic, dynamic>,
        );

        final currentCount = (eventData['currentParticipants'] ?? 1) as int;
        await eventRef.update({'currentParticipants': currentCount - 1});
      }

      return true;
    } catch (e) {
      print('Error leaving team: $e');
      return false;
    }
  }
}

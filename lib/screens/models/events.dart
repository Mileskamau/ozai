// models/events.dart
class Event {
  final String id;
  final String title;
  final String description;
  final String organizer;
  final String type;
  final String date;
  final String prizePool;
  final double tournament_amount;
  final int maxParticipants;
  final int currentParticipants;
  final String rules;
  final String status;
  final String thumbnail;
  final bool isFeatured;
  final bool hasTeams;
  final int teamSize;
  final int totalTeams;

  Event({
    required this.id,
    required this.title,
    required this.description,
    required this.organizer,
    required this.type,
    required this.date,
    required this.prizePool,
    required this.tournament_amount,
    required this.maxParticipants,
    required this.currentParticipants,
    required this.rules,
    required this.status,
    required this.thumbnail,
    required this.isFeatured,
    this.hasTeams = false,
    this.teamSize = 4,
    this.totalTeams = 25,
  });

  // Add this factory constructor to create Event from Map
  factory Event.fromMap(Map<String, dynamic> map, String id) {
    return Event(
      id: id,
      title: map['title'] ?? 'No Title',
      description: map['description'] ?? 'No Description',
      organizer: map['organizer'] ?? 'Unknown Organizer',
      type: map['type'] ?? 'Tournament',
      date: map['date'] ?? '',
      prizePool: map['prizePool']?.toString() ?? '0',
      tournament_amount: (map['tournament_amount'] ?? 0).toDouble(),
      maxParticipants: (map['maxParticipants'] ?? 0).toInt(),
      currentParticipants: (map['currentParticipants'] ?? 0).toInt(),
      rules: map['rules'] ?? 'No rules specified',
      status: map['status'] ?? 'active',
      thumbnail: map['thumbnail'] ?? '',
      isFeatured: map['isFeatured'] ?? false,
      hasTeams: map['hasTeams'] ?? false,
      teamSize: (map['teamSize'] ?? 4).toInt(),
      totalTeams: (map['totalTeams'] ?? 25).toInt(),
    );
  }
}

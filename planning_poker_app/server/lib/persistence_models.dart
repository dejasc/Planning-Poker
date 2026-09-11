class PersistentStorePayload {
  PersistentStorePayload({required this.sessions});

  factory PersistentStorePayload.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawSessions =
        (json['sessions'] as List<dynamic>? ?? <dynamic>[]);
    return PersistentStorePayload(
      sessions: rawSessions
          .map(
            (dynamic item) =>
                SessionSnapshot.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  final List<SessionSnapshot> sessions;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'sessions': sessions
        .map((SessionSnapshot session) => session.toJson())
        .toList(),
  };
}

class SessionSnapshot {
  SessionSnapshot({
    required this.id,
    required this.code,
    required this.hostId,
    required this.deck,
    required this.title,
    required this.createdAt,
    required this.status,
    required this.participants,
    required this.votes,
  });

  factory SessionSnapshot.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawParticipants =
        (json['participants'] as List<dynamic>? ?? <dynamic>[]);
    final Map<String, dynamic> rawVotes =
        (json['votes'] as Map<String, dynamic>? ?? <String, dynamic>{});
    return SessionSnapshot(
      id: (json['id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      hostId: (json['hostId'] ?? '').toString(),
      deck: (json['deck'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString())?.toUtc() ??
          DateTime.now().toUtc(),
      status: (json['status'] ?? 'waiting').toString(),
      participants: rawParticipants
          .map(
            (dynamic item) =>
                ParticipantSnapshot.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      votes: rawVotes.map(
        (String key, dynamic value) =>
            MapEntry<String, String>(key, value.toString()),
      ),
    );
  }

  final String id;
  final String code;
  final String hostId;
  final String deck;
  final String title;
  final DateTime createdAt;
  final String status;
  final List<ParticipantSnapshot> participants;
  final Map<String, String> votes;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'code': code,
    'hostId': hostId,
    'deck': deck,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'status': status,
    'participants': participants
        .map((ParticipantSnapshot participant) => participant.toJson())
        .toList(),
    'votes': votes,
  };
}

class ParticipantSnapshot {
  ParticipantSnapshot({
    required this.id,
    required this.name,
    required this.isHost,
    required this.connected,
  });

  factory ParticipantSnapshot.fromJson(Map<String, dynamic> json) {
    return ParticipantSnapshot(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      isHost: json['isHost'] == true,
      connected: json['connected'] == true,
    );
  }

  final String id;
  final String name;
  final bool isHost;
  final bool connected;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'isHost': isHost,
    'connected': connected,
  };
}

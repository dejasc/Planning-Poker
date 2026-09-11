class SessionView {
  SessionView({
    required this.id,
    required this.code,
    required this.title,
    required this.deck,
    required this.status,
    required this.hostId,
    required this.participants,
  });

  factory SessionView.fromJson(Map<String, dynamic> json) {
    return SessionView(
      id: json['id'].toString(),
      code: json['code'].toString(),
      title: json['title'].toString(),
      deck: json['deck'].toString(),
      status: json['status'].toString(),
      hostId: json['hostId'].toString(),
      participants: (json['participants'] as List<dynamic>)
          .map(
            (dynamic item) =>
                ParticipantView.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  final String id;
  final String code;
  final String title;
  final String deck;
  final String status;
  final String hostId;
  final List<ParticipantView> participants;
}

class ParticipantView {
  ParticipantView({
    required this.id,
    required this.name,
    required this.isHost,
    required this.connected,
    required this.hasVoted,
    required this.vote,
  });

  factory ParticipantView.fromJson(Map<String, dynamic> json) {
    return ParticipantView(
      id: json['id'].toString(),
      name: json['name'].toString(),
      isHost: json['isHost'] == true,
      connected: json['connected'] != false,
      hasVoted: json['hasVoted'] == true,
      vote: json['vote']?.toString(),
    );
  }

  final String id;
  final String name;
  final bool isHost;
  final bool connected;
  final bool hasVoted;
  final String? vote;
}

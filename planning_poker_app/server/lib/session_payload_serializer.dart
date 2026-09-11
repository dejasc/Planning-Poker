import 'package:server/session_models.dart';

class SessionPayloadSerializer {
  Map<String, dynamic> buildSessionPayload(Session session, String viewerId) {
    final List<Map<String, dynamic>> participants = session.participants.values
        .map((Participant participant) {
          final bool hasVoted = session.votes.containsKey(participant.id);
          String? vote;
          if (session.isRevealed) {
            vote = session.votes[participant.id];
          } else if (participant.id == viewerId) {
            vote = session.votes[participant.id];
          }

          return <String, dynamic>{
            'id': participant.id,
            'name': participant.name,
            'isHost': participant.isHost,
            'connected': participant.connected,
            'hasVoted': hasVoted,
            'vote': vote,
          };
        })
        .toList();

    return <String, dynamic>{
      'id': session.id,
      'code': session.code,
      'title': session.title,
      'deck': session.deck,
      'status': session.status,
      'hostId': session.hostId,
      'participants': participants,
      'votesRevealed': session.isRevealed,
    };
  }
}

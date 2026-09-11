import 'dart:async';

import 'package:collection/collection.dart';
import 'package:server/session_models.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class SessionMembershipManager {
  SessionMembershipManager({
    required this.sessionsById,
    required this.sessionIdByCode,
    required this.contextsBySocket,
    required this.disconnectTimers,
    required this.reconnectGracePeriod,
    required this.broadcastSession,
    required this.schedulePersist,
  });

  final Map<String, Session> sessionsById;
  final Map<String, String> sessionIdByCode;
  final Map<WebSocketChannel, ConnectionContext> contextsBySocket;
  final Map<String, Timer> disconnectTimers;
  final Duration reconnectGracePeriod;
  final void Function(Session session) broadcastSession;
  final void Function() schedulePersist;

  void handleSocketDisconnected(WebSocketChannel socket) {
    final ConnectionContext? context = contextsBySocket.remove(socket);
    if (context == null) {
      return;
    }

    final Session? session = sessionsById[context.sessionId];
    if (session == null) {
      return;
    }

    final Participant? participant =
        session.participants[context.participantId];
    if (participant == null) {
      broadcastSession(session);
      return;
    }

    participant.connected = false;
    _scheduleDisconnectRemoval(session.id, context.participantId);
    schedulePersist();
    broadcastSession(session);
  }

  bool isParticipantConnected(String sessionId, String participantId) {
    return contextsBySocket.values.any(
      (ConnectionContext ctx) =>
          ctx.sessionId == sessionId && ctx.participantId == participantId,
    );
  }

  void markParticipantRejoined(String sessionId, String participantId) {
    disconnectTimers.remove(_disconnectKey(sessionId, participantId))?.cancel();
    final Session? session = sessionsById[sessionId];
    if (session == null) {
      return;
    }
    final Participant? participant = session.participants[participantId];
    if (participant != null) {
      participant.connected = true;
      schedulePersist();
    }
  }

  void deleteSession(Session session) {
    for (final String participantId in session.participants.keys) {
      disconnectTimers
          .remove(_disconnectKey(session.id, participantId))
          ?.cancel();
    }
    sessionsById.remove(session.id);
    sessionIdByCode.remove(session.code);
    contextsBySocket.removeWhere((WebSocketChannel _, ConnectionContext ctx) {
      return ctx.sessionId == session.id;
    });
    schedulePersist();
  }

  void promoteHostIfNeeded(Session session) {
    final Participant? activeHost = session.participants.values
        .firstWhereOrNull((Participant participant) => participant.isHost);
    if (activeHost != null) {
      return;
    }

    final Participant? newHost =
        session.participants.values.firstWhereOrNull(
          (Participant p) => p.connected,
        ) ??
        session.participants.values.firstOrNull;
    if (newHost != null) {
      for (final Participant participant in session.participants.values) {
        participant.isHost = false;
      }
      newHost.isHost = true;
      session.hostId = newHost.id;
    }
  }

  String _disconnectKey(String sessionId, String participantId) =>
      '$sessionId::$participantId';

  void _scheduleDisconnectRemoval(String sessionId, String participantId) {
    final String key = _disconnectKey(sessionId, participantId);
    disconnectTimers.remove(key)?.cancel();
    disconnectTimers[key] = Timer(reconnectGracePeriod, () {
      disconnectTimers.remove(key);
      final Session? session = sessionsById[sessionId];
      if (session == null) {
        return;
      }
      _removeParticipant(session, participantId);
    });
  }

  void _removeParticipant(Session session, String participantId) {
    final Participant? removed = session.participants.remove(participantId);
    if (removed == null) {
      return;
    }
    session.votes.remove(participantId);
    contextsBySocket.removeWhere((WebSocketChannel _, ConnectionContext ctx) {
      return ctx.sessionId == session.id && ctx.participantId == participantId;
    });

    if (session.participants.isEmpty) {
      deleteSession(session);
      return;
    }

    if (removed.isHost) {
      promoteHostIfNeeded(session);
      session.status = 'waiting';
    }
    schedulePersist();
    broadcastSession(session);
  }
}

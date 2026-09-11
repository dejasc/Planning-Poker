import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:server/persistence_models.dart';
import 'package:server/session_membership_manager.dart';
import 'package:server/session_models.dart';
import 'package:server/session_payload_serializer.dart';
import 'package:server/session_persistence_store.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class SessionCoordinator {
  SessionCoordinator({
    required this.persistenceStore,
    this.reconnectGracePeriod = const Duration(seconds: 60),
    this.persistenceDebounce = const Duration(milliseconds: 150),
  });

  final SessionPersistenceStore persistenceStore;
  final Duration reconnectGracePeriod;
  final Duration persistenceDebounce;

  final Map<String, Session> _sessionsById = <String, Session>{};
  final Map<String, String> _sessionIdByCode = <String, String>{};
  final Map<WebSocketChannel, ConnectionContext> _contextsBySocket =
      <WebSocketChannel, ConnectionContext>{};
  final Map<String, Timer> _disconnectTimers = <String, Timer>{};
  final Random _random = Random();
  final SessionPayloadSerializer _payloadSerializer =
      SessionPayloadSerializer();

  late final SessionMembershipManager _membershipManager =
      SessionMembershipManager(
        sessionsById: _sessionsById,
        sessionIdByCode: _sessionIdByCode,
        contextsBySocket: _contextsBySocket,
        disconnectTimers: _disconnectTimers,
        reconnectGracePeriod: reconnectGracePeriod,
        broadcastSession: _broadcastSession,
        schedulePersist: _schedulePersist,
      );

  Timer? _persistTimer;

  Future<void> initialize() => _loadFromDisk();

  void sendConnected(WebSocketChannel socket) {
    _send(socket, <String, dynamic>{
      'type': 'connected',
      'message': 'Connected to planning poker server.',
    });
  }

  void sendError(WebSocketChannel socket, String message) {
    _send(socket, <String, dynamic>{'type': 'error', 'message': message});
  }

  void handleCreateSession(
    WebSocketChannel socket,
    Map<String, dynamic> message,
  ) {
    final String displayName = _cleanName(message['displayName']?.toString());
    final String deck = (message['deck'] ?? '').toString().toLowerCase();
    final String title = (message['title'] ?? 'Planning Session')
        .toString()
        .trim();

    if (displayName.isEmpty) {
      sendError(socket, 'Display name is required.');
      return;
    }
    if (deck != 'fibonacci' && deck != 'tshirt') {
      sendError(socket, 'Deck must be either fibonacci or tshirt.');
      return;
    }

    final String sessionId = _makeId();
    final String hostId = _makeId();
    final String code = _generateSessionCode();
    final Session session = Session(
      id: sessionId,
      code: code,
      hostId: hostId,
      deck: deck,
      title: title.isEmpty ? 'Planning Session' : title,
      createdAt: DateTime.now().toUtc(),
    );
    session.participants[hostId] = Participant(
      id: hostId,
      name: displayName,
      isHost: true,
    );
    _sessionsById[sessionId] = session;
    _sessionIdByCode[code] = sessionId;
    _contextsBySocket[socket] = ConnectionContext(
      socket: socket,
      participantId: hostId,
      sessionId: sessionId,
    );

    _send(socket, <String, dynamic>{
      'type': 'joined',
      'participantId': hostId,
      'session': _payloadSerializer.buildSessionPayload(session, hostId),
    });
    _schedulePersist();
    _broadcastSession(session);
  }

  void handleJoinSession(
    WebSocketChannel socket,
    Map<String, dynamic> message,
  ) {
    final String displayName = _cleanName(message['displayName']?.toString());
    final String code = (message['code'] ?? '').toString().trim().toUpperCase();

    if (displayName.isEmpty) {
      sendError(socket, 'Display name is required.');
      return;
    }
    if (code.length != 6) {
      sendError(socket, 'Session code must be 6 characters.');
      return;
    }

    final String? sessionId = _sessionIdByCode[code];
    final Session? session = sessionId == null
        ? null
        : _sessionsById[sessionId];
    if (session == null) {
      sendError(socket, 'Session not found.');
      return;
    }

    final String uniqueName = _dedupeName(session, displayName);
    final String participantId = _makeId();
    session.participants[participantId] = Participant(
      id: participantId,
      name: uniqueName,
      isHost: false,
    );

    _contextsBySocket[socket] = ConnectionContext(
      socket: socket,
      participantId: participantId,
      sessionId: session.id,
    );

    _send(socket, <String, dynamic>{
      'type': 'joined',
      'participantId': participantId,
      'session': _payloadSerializer.buildSessionPayload(session, participantId),
    });
    _schedulePersist();
    _broadcastSession(session);
  }

  void handleRejoinSession(
    WebSocketChannel socket,
    Map<String, dynamic> message,
  ) {
    final String code = (message['code'] ?? '').toString().trim().toUpperCase();
    final String participantId = (message['participantId'] ?? '')
        .toString()
        .trim();
    if (code.length != 6 || participantId.isEmpty) {
      sendError(socket, 'Rejoin requires session code and participant id.');
      return;
    }

    final String? sessionId = _sessionIdByCode[code];
    final Session? session = sessionId == null
        ? null
        : _sessionsById[sessionId];
    if (session == null) {
      sendError(socket, 'Session not found.');
      return;
    }

    final Participant? participant = session.participants[participantId];
    if (participant == null) {
      sendError(socket, 'Participant could not be resumed. Join again.');
      return;
    }

    if (_membershipManager.isParticipantConnected(session.id, participantId)) {
      sendError(socket, 'Participant is already connected.');
      return;
    }

    _membershipManager.markParticipantRejoined(session.id, participantId);
    _contextsBySocket[socket] = ConnectionContext(
      socket: socket,
      participantId: participantId,
      sessionId: session.id,
    );

    _send(socket, <String, dynamic>{
      'type': 'joined',
      'participantId': participantId,
      'session': _payloadSerializer.buildSessionPayload(session, participantId),
    });
    _schedulePersist();
    _broadcastSession(session);
  }

  void handleStartVoting(
    WebSocketChannel socket,
    Map<String, dynamic> message,
  ) {
    final Session? session = _sessionFromSocket(socket);
    if (session == null) {
      sendError(socket, 'You are not in a session.');
      return;
    }
    final String actorId = _actorId(socket, message);
    if (!_isHost(session, actorId)) {
      sendError(socket, 'Only host can start voting.');
      return;
    }
    session.status = 'voting';
    session.votes.clear();
    _schedulePersist();
    _broadcastSession(session);
  }

  void handleSubmitVote(WebSocketChannel socket, Map<String, dynamic> message) {
    final Session? session = _sessionFromSocket(socket);
    if (session == null) {
      sendError(socket, 'You are not in a session.');
      return;
    }
    if (session.status != 'voting') {
      sendError(socket, 'Voting is not active.');
      return;
    }

    final String actorId = _actorId(socket, message);
    if (!session.participants.containsKey(actorId)) {
      sendError(socket, 'Participant is not in this session.');
      return;
    }
    final String vote = (message['vote'] ?? '').toString().trim().toUpperCase();
    if (!_isVoteValid(session.deck, vote)) {
      sendError(socket, 'Vote is invalid for this session deck.');
      return;
    }
    session.votes[actorId] = vote;
    _schedulePersist();
    _broadcastSession(session);
  }

  void handleRevealVotes(
    WebSocketChannel socket,
    Map<String, dynamic> message,
  ) {
    final Session? session = _sessionFromSocket(socket);
    if (session == null) {
      sendError(socket, 'You are not in a session.');
      return;
    }
    final String actorId = _actorId(socket, message);
    if (!_isHost(session, actorId)) {
      sendError(socket, 'Only host can reveal votes.');
      return;
    }
    if (session.status != 'voting') {
      sendError(socket, 'Session is not currently voting.');
      return;
    }
    session.status = 'revealed';
    _schedulePersist();
    _broadcastSession(session);
  }

  void handleResetRound(WebSocketChannel socket, Map<String, dynamic> message) {
    final Session? session = _sessionFromSocket(socket);
    if (session == null) {
      sendError(socket, 'You are not in a session.');
      return;
    }
    final String actorId = _actorId(socket, message);
    if (!_isHost(session, actorId)) {
      sendError(socket, 'Only host can reset round.');
      return;
    }

    session.status = 'voting';
    session.votes.clear();
    _schedulePersist();
    _broadcastSession(session);
  }

  void handleEndSession(WebSocketChannel socket, Map<String, dynamic> message) {
    final Session? session = _sessionFromSocket(socket);
    if (session == null) {
      sendError(socket, 'You are not in a session.');
      return;
    }
    final String actorId = _actorId(socket, message);
    if (!_isHost(session, actorId)) {
      sendError(socket, 'Only host can end session.');
      return;
    }

    for (final ConnectionContext context in _contextsBySocket.values.where(
      (ConnectionContext c) => c.sessionId == session.id,
    )) {
      _send(context.socket, <String, dynamic>{
        'type': 'session_ended',
        'message': 'Host ended the session.',
      });
    }
    _membershipManager.deleteSession(session);
    _schedulePersist();
  }

  void _broadcastSession(Session session) {
    final Iterable<ConnectionContext> targets = _contextsBySocket.values.where(
      (ConnectionContext context) => context.sessionId == session.id,
    );
    for (final ConnectionContext context in targets) {
      _send(context.socket, <String, dynamic>{
        'type': 'session_updated',
        'session': _payloadSerializer.buildSessionPayload(
          session,
          context.participantId,
        ),
      });
    }
  }

  String _dedupeName(Session session, String requestedName) {
    final Set<String> currentNames = session.participants.values
        .map((Participant p) => p.name.toLowerCase())
        .toSet();
    if (!currentNames.contains(requestedName.toLowerCase())) {
      return requestedName;
    }

    var index = 2;
    while (currentNames.contains('$requestedName $index'.toLowerCase())) {
      index++;
    }
    return '$requestedName $index';
  }

  String _cleanName(String? name) {
    if (name == null) {
      return '';
    }
    return name.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  String _generateSessionCode() {
    const String chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    while (true) {
      final String code = List<String>.generate(
        6,
        (_) => chars[_random.nextInt(chars.length)],
      ).join();
      if (!_sessionIdByCode.containsKey(code)) {
        return code;
      }
    }
  }

  bool _isVoteValid(String deck, String vote) {
    final List<String> allowed = deck == 'tshirt' ? tshirtDeck : fibonacciDeck;
    return allowed.contains(vote);
  }

  bool _isHost(Session session, String participantId) =>
      participantId == session.hostId;

  String _actorId(WebSocketChannel socket, Map<String, dynamic> message) {
    final ConnectionContext? context = _contextsBySocket[socket];
    final String sentId = (message['participantId'] ?? '').toString();
    if (context == null) {
      return sentId;
    }
    return context.participantId;
  }

  Session? _sessionFromSocket(WebSocketChannel socket) {
    final ConnectionContext? context = _contextsBySocket[socket];
    if (context == null) {
      return null;
    }
    return _sessionsById[context.sessionId];
  }

  String _makeId() {
    final int micros = DateTime.now().microsecondsSinceEpoch;
    final int rand = _random.nextInt(1 << 32);
    return '$micros-$rand';
  }

  void _send(WebSocketChannel socket, Map<String, dynamic> payload) {
    socket.sink.add(jsonEncode(payload));
  }

  Future<void> _loadFromDisk() async {
    final List<SessionSnapshot> snapshots = await persistenceStore.load();
    _sessionsById.clear();
    _sessionIdByCode.clear();

    for (final SessionSnapshot snapshot in snapshots) {
      if (snapshot.id.isEmpty || snapshot.code.isEmpty) {
        continue;
      }
      final Session session = Session(
        id: snapshot.id,
        code: snapshot.code,
        hostId: snapshot.hostId,
        deck: snapshot.deck,
        title: snapshot.title,
        createdAt: snapshot.createdAt,
      );
      session.status = snapshot.status;
      for (final ParticipantSnapshot participant in snapshot.participants) {
        if (participant.id.isEmpty || participant.name.isEmpty) {
          continue;
        }
        session.participants[participant.id] = Participant(
          id: participant.id,
          name: participant.name,
          isHost: participant.isHost,
          connected: false,
        );
      }
      session.votes.addAll(snapshot.votes);
      _membershipManager.promoteHostIfNeeded(session);
      _sessionsById[session.id] = session;
      _sessionIdByCode[session.code] = session.id;
    }
  }

  void _schedulePersist() {
    _persistTimer?.cancel();
    _persistTimer = Timer(persistenceDebounce, () {
      unawaited(_persistNow());
    });
  }

  Future<void> _persistNow() async {
    await persistenceStore.save(_sessionsById.values);
  }

  void handleSocketDisconnected(WebSocketChannel socket) {
    _membershipManager.handleSocketDisconnected(socket);
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:server/session_coordinator.dart';
import 'package:server/session_persistence_store.dart';

class PlanningPokerServer {
  static const Duration defaultRetentionWindow = Duration(hours: 24);

  PlanningPokerServer({
    String? persistenceFilePath,
    Duration? retentionWindow,
  }) {
    final SessionPersistenceStore persistenceStore = SessionPersistenceStore(
      persistenceFilePath:
          persistenceFilePath ??
          '${Directory.current.path}/.planning_poker/sessions.json',
      retentionWindow: retentionWindow ?? defaultRetentionWindow,
    );
    _coordinator = SessionCoordinator(persistenceStore: persistenceStore);
  }

  late final SessionCoordinator _coordinator;
  late final Map<String, void Function(WebSocketChannel, Map<String, dynamic>)>
  _commandHandlers;

  Future<HttpServer> start({int port = 8080}) async {
    _commandHandlers =
        <String, void Function(WebSocketChannel, Map<String, dynamic>)>{
          'create_session': _coordinator.handleCreateSession,
          'join_session': _coordinator.handleJoinSession,
          'rejoin_session': _coordinator.handleRejoinSession,
          'start_voting': _coordinator.handleStartVoting,
          'submit_vote': _coordinator.handleSubmitVote,
          'reveal_votes': _coordinator.handleRevealVotes,
          'reset_round': _coordinator.handleResetRound,
          'end_session': _coordinator.handleEndSession,
        };
    await _coordinator.initialize();

    final Handler handler = Pipeline()
        .addMiddleware(logRequests())
        .addHandler(
          Cascade()
              .add(_healthHandler)
              .add(
                webSocketHandler(
                  _onSocketConnected,
                  pingInterval: const Duration(seconds: 20),
                ),
              )
              .handler,
        );

    return shelf_io.serve(handler, InternetAddress.anyIPv4, port);
  }

  Response _healthHandler(Request request) {
    if (request.url.path == 'health') {
      return Response.ok('ok');
    }
    return Response.notFound('Not Found');
  }

  void _onSocketConnected(WebSocketChannel socket, String? _) {
    socket.stream.listen(
      (dynamic raw) => _handleMessage(socket, raw),
      onDone: () => _coordinator.handleSocketDisconnected(socket),
      onError: (_) => _coordinator.handleSocketDisconnected(socket),
    );
    _coordinator.sendConnected(socket);
  }

  void _handleMessage(WebSocketChannel socket, dynamic raw) {
    Map<String, dynamic> message;
    try {
      message = jsonDecode(raw as String) as Map<String, dynamic>;
    } catch (_) {
      _coordinator.sendError(socket, 'Malformed JSON message.');
      return;
    }

    final String type = (message['type'] ?? '').toString();
    final handler = _commandHandlers[type];
    if (handler != null) {
      handler(socket, message);
    } else {
      _coordinator.sendError(socket, 'Unknown message type: $type');
    }
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:server/planning_poker_server.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/io.dart';

void main() {
  test(
    'multiplayer flow enforces host-only reveal and supports reset',
    () async {
      final String persistencePath = await _uniquePersistencePath();
      addTearDown(() => _cleanupPersistencePath(persistencePath));

      final PlanningPokerServer app = PlanningPokerServer(
        persistenceFilePath: persistencePath,
      );
      final server = await app.start(port: 0);
      addTearDown(server.close);

      final String baseUrl = 'ws://127.0.0.1:${server.port}';

      final host = _SocketHarness.connect(baseUrl);
      addTearDown(host.close);
      await host.nextOfType('connected');

      host.send(<String, dynamic>{
        'type': 'create_session',
        'displayName': 'Host',
        'title': 'Sprint Planning',
        'deck': 'fibonacci',
      });

      final Map<String, dynamic> hostJoined = await host.nextOfType('joined');
      final Map<String, dynamic> hostSession =
          hostJoined['session'] as Map<String, dynamic>;
      final String code = hostSession['code'] as String;

      final p1 = _SocketHarness.connect(baseUrl);
      addTearDown(p1.close);
      await p1.nextOfType('connected');
      p1.send(<String, dynamic>{
        'type': 'join_session',
        'displayName': 'Alice',
        'code': code,
      });
      final Map<String, dynamic> p1Joined = await p1.nextOfType('joined');

      final p2 = _SocketHarness.connect(baseUrl);
      addTearDown(p2.close);
      await p2.nextOfType('connected');
      p2.send(<String, dynamic>{
        'type': 'join_session',
        'displayName': 'Bob',
        'code': code,
      });
      final Map<String, dynamic> p2Joined = await p2.nextOfType('joined');

      host.send(<String, dynamic>{'type': 'start_voting'});
      await host.nextSessionStatus('voting');

      host.send(<String, dynamic>{'type': 'submit_vote', 'vote': '5'});
      p1.send(<String, dynamic>{'type': 'submit_vote', 'vote': '8'});
      p2.send(<String, dynamic>{'type': 'submit_vote', 'vote': '13'});

      await host.nextMessageWhere((Map<String, dynamic> message) {
        if (message['type'] != 'session_updated') {
          return false;
        }
        final Map<String, dynamic> session =
            message['session'] as Map<String, dynamic>;
        final List<dynamic> participants =
            session['participants'] as List<dynamic>;
        final int voted = participants
            .cast<Map<String, dynamic>>()
            .where(
              (Map<String, dynamic> participant) =>
                  participant['hasVoted'] == true,
            )
            .length;
        return session['status'] == 'voting' && voted == 3;
      });

      final Map<String, dynamic> p1JoinedSession =
          p1Joined['session'] as Map<String, dynamic>;
      final String p1Id = p1JoinedSession['participants']
          .cast<Map<String, dynamic>>()
          .firstWhere(
            (Map<String, dynamic> participant) =>
                participant['name'] == 'Alice',
          )['id']
          .toString();

      p1.send(<String, dynamic>{'type': 'reveal_votes', 'participantId': p1Id});
      final Map<String, dynamic> revealDenied = await p1.nextOfType('error');
      expect(revealDenied['message'], contains('Only host can reveal votes'));

      host.send(<String, dynamic>{'type': 'reveal_votes'});
      final Map<String, dynamic> revealed = await host.nextSessionStatus(
        'revealed',
      );
      final Map<String, dynamic> revealedSession =
          revealed['session'] as Map<String, dynamic>;

      final List<dynamic> participants =
          revealedSession['participants'] as List<dynamic>;
      final bool hasVisibleVotes = participants
          .cast<Map<String, dynamic>>()
          .every(
            (Map<String, dynamic> participant) => participant['vote'] != null,
          );
      expect(hasVisibleVotes, isTrue);

      host.send(<String, dynamic>{'type': 'reset_round'});
      final Map<String, dynamic> reset = await host.nextMessageWhere((
        Map<String, dynamic> message,
      ) {
        if (message['type'] != 'session_updated') {
          return false;
        }
        final Map<String, dynamic> session =
            message['session'] as Map<String, dynamic>;
        if (session['status'] != 'voting') {
          return false;
        }
        final List<dynamic> participants =
            session['participants'] as List<dynamic>;
        return participants.cast<Map<String, dynamic>>().every(
          (Map<String, dynamic> participant) =>
              participant['hasVoted'] == false,
        );
      });
      final Map<String, dynamic> resetSession =
          reset['session'] as Map<String, dynamic>;
      final List<dynamic> resetParticipants =
          resetSession['participants'] as List<dynamic>;

      final bool votesCleared = resetParticipants
          .cast<Map<String, dynamic>>()
          .every(
            (Map<String, dynamic> participant) =>
                participant['hasVoted'] == false,
          );
      expect(votesCleared, isTrue);

      expect((hostJoined['participantId'] as String).isNotEmpty, isTrue);
      expect((p2Joined['participantId'] as String).isNotEmpty, isTrue);
    },
  );

  test('session persists across server restart and supports rejoin', () async {
    final String persistencePath = await _uniquePersistencePath();
    addTearDown(() => _cleanupPersistencePath(persistencePath));

    final PlanningPokerServer app1 = PlanningPokerServer(
      persistenceFilePath: persistencePath,
    );
    final server1 = await app1.start(port: 0);

    final String url1 = 'ws://127.0.0.1:${server1.port}';
    final host1 = _SocketHarness.connect(url1);
    await host1.nextOfType('connected');
    host1.send(<String, dynamic>{
      'type': 'create_session',
      'displayName': 'Host',
      'title': 'Persistence Check',
      'deck': 'fibonacci',
    });

    final Map<String, dynamic> joined1 = await host1.nextOfType('joined');
    final String participantId = joined1['participantId'].toString();
    final Map<String, dynamic> createdSession =
        joined1['session'] as Map<String, dynamic>;
    final String code = createdSession['code'].toString();

    await host1.close();
    await server1.close(force: true);
    await Future<void>.delayed(const Duration(milliseconds: 350));

    final PlanningPokerServer app2 = PlanningPokerServer(
      persistenceFilePath: persistencePath,
    );
    final server2 = await app2.start(port: 0);
    addTearDown(server2.close);

    final String url2 = 'ws://127.0.0.1:${server2.port}';
    final host2 = _SocketHarness.connect(url2);
    addTearDown(host2.close);
    await host2.nextOfType('connected');

    host2.send(<String, dynamic>{
      'type': 'rejoin_session',
      'displayName': 'Host',
      'code': code,
      'participantId': participantId,
    });

    final Map<String, dynamic> rejoined = await host2.nextOfType('joined');
    final Map<String, dynamic> rejoinedSession =
        rejoined['session'] as Map<String, dynamic>;
    expect(rejoinedSession['code'], code);
    expect(rejoined['participantId'], participantId);
  });

  test('startup retention prunes expired sessions from persistence', () async {
    final String persistencePath = await _uniquePersistencePath();
    addTearDown(() => _cleanupPersistencePath(persistencePath));

    final DateTime now = DateTime.now().toUtc();
    final String oldCreatedAt = now
        .subtract(const Duration(days: 3))
        .toIso8601String();
    final String freshCreatedAt = now
        .subtract(const Duration(hours: 2))
        .toIso8601String();

    final Map<String, dynamic> payload = <String, dynamic>{
      'sessions': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'old-s1',
          'code': 'OLD111',
          'hostId': 'h-old',
          'deck': 'fibonacci',
          'title': 'Old Session',
          'createdAt': oldCreatedAt,
          'status': 'waiting',
          'participants': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'h-old',
              'name': 'Old Host',
              'isHost': true,
              'connected': false,
            },
          ],
          'votes': <String, String>{},
        },
        <String, dynamic>{
          'id': 'new-s1',
          'code': 'NEW111',
          'hostId': 'h-new',
          'deck': 'fibonacci',
          'title': 'Fresh Session',
          'createdAt': freshCreatedAt,
          'status': 'waiting',
          'participants': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'h-new',
              'name': 'Fresh Host',
              'isHost': true,
              'connected': false,
            },
          ],
          'votes': <String, String>{},
        },
      ],
    };

    final File persistenceFile = File(persistencePath);
    await persistenceFile.parent.create(recursive: true);
    await persistenceFile.writeAsString(jsonEncode(payload), flush: true);

    final PlanningPokerServer serverApp = PlanningPokerServer(
      persistenceFilePath: persistencePath,
      retentionWindow: const Duration(hours: 24),
    );
    final server = await serverApp.start(port: 0);
    addTearDown(server.close);

    final _SocketHarness joiner = _SocketHarness.connect(
      'ws://127.0.0.1:${server.port}',
    );
    addTearDown(joiner.close);
    await joiner.nextOfType('connected');

    joiner.send(<String, dynamic>{
      'type': 'join_session',
      'displayName': 'Late Joiner',
      'code': 'OLD111',
    });
    final Map<String, dynamic> oldJoinError = await joiner.nextOfType('error');
    expect(oldJoinError['message'], contains('Session not found'));

    joiner.send(<String, dynamic>{
      'type': 'join_session',
      'displayName': 'Late Joiner',
      'code': 'NEW111',
    });
    final Map<String, dynamic> freshJoin = await joiner.nextOfType('joined');
    final Map<String, dynamic> freshSession =
        freshJoin['session'] as Map<String, dynamic>;
    expect(freshSession['code'], 'NEW111');
  });
}

Future<String> _uniquePersistencePath() async {
  final Directory dir = await Directory.systemTemp.createTemp(
    'planning_poker_server_test_',
  );
  return '${dir.path}/sessions.json';
}

Future<void> _cleanupPersistencePath(String path) async {
  final File file = File(path);
  if (await file.exists()) {
    await file.delete();
  }
  final Directory dir = file.parent;
  if (await dir.exists()) {
    await dir.delete(recursive: true);
  }
}

class _SocketHarness {
  _SocketHarness._(this.channel, this._subscription);

  final IOWebSocketChannel channel;
  final StreamSubscription<dynamic> _subscription;
  final List<Map<String, dynamic>> _messages = <Map<String, dynamic>>[];
  final StreamController<void> _newMessage = StreamController<void>.broadcast();

  static _SocketHarness connect(String url) {
    final IOWebSocketChannel channel = IOWebSocketChannel.connect(
      Uri.parse(url),
    );
    late final _SocketHarness harness;
    final StreamSubscription<dynamic> subscription = channel.stream.listen((
      dynamic raw,
    ) {
      final Map<String, dynamic> payload =
          jsonDecode(raw as String) as Map<String, dynamic>;
      harness._messages.add(payload);
      harness._newMessage.add(null);
    });
    harness = _SocketHarness._(channel, subscription);
    return harness;
  }

  void send(Map<String, dynamic> message) {
    channel.sink.add(jsonEncode(message));
  }

  Future<Map<String, dynamic>> nextOfType(String type) async {
    return _nextWhere(
      (Map<String, dynamic> message) => message['type'] == type,
    );
  }

  Future<Map<String, dynamic>> nextSessionStatus(String status) async {
    return _nextWhere((Map<String, dynamic> message) {
      if (message['type'] != 'session_updated') {
        return false;
      }
      final Map<String, dynamic> session =
          message['session'] as Map<String, dynamic>;
      return session['status'] == status;
    });
  }

  Future<Map<String, dynamic>> nextMessageWhere(
    bool Function(Map<String, dynamic> message) predicate,
  ) {
    return _nextWhere(predicate);
  }

  Future<Map<String, dynamic>> _nextWhere(
    bool Function(Map<String, dynamic> message) predicate,
  ) async {
    final Stopwatch timeoutWatch = Stopwatch()..start();
    while (timeoutWatch.elapsed < const Duration(seconds: 5)) {
      final int index = _messages.indexWhere(predicate);
      if (index >= 0) {
        return _messages.removeAt(index);
      }
      try {
        await _newMessage.stream.first.timeout(
          const Duration(milliseconds: 500),
        );
      } on TimeoutException {
        // Continue looping until full timeout elapses.
      }
    }
    fail('Timed out waiting for message that matches predicate.');
  }

  Future<void> close() async {
    await _subscription.cancel();
    await channel.sink.close();
    await _newMessage.close();
  }
}

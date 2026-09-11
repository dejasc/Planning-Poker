import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:planning_poker_app/models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class PlanningPokerClient extends ChangeNotifier {
  static const String _prefServerUrl = 'resume_server_url';
  static const String _prefDisplayName = 'resume_display_name';
  static const String _prefSessionCode = 'resume_session_code';
  static const String _prefParticipantId = 'resume_participant_id';

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  String? _lastServerUrl;
  String? _lastDisplayName;
  String? _lastSessionCode;
  String? _lastParticipantId;

  SessionView? session;
  String? participantId;
  String? lastError;
  bool isBusy = false;

  bool get canResume =>
      _lastServerUrl != null &&
      _lastDisplayName != null &&
      _lastSessionCode != null &&
      _lastParticipantId != null;

  Future<void> loadResumeData() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _lastServerUrl = prefs.getString(_prefServerUrl);
    _lastDisplayName = prefs.getString(_prefDisplayName);
    _lastSessionCode = prefs.getString(_prefSessionCode);
    _lastParticipantId = prefs.getString(_prefParticipantId);
    notifyListeners();
  }

  Future<void> connectAndCreateSession({
    required String serverUrl,
    required String displayName,
    required String title,
    required String deck,
  }) async {
    _lastServerUrl = serverUrl;
    _lastDisplayName = displayName;
    _lastSessionCode = null;
    _lastParticipantId = null;
    final bool connected = await _connect(serverUrl);
    if (!connected) {
      return;
    }
    _send(<String, dynamic>{
      'type': 'create_session',
      'displayName': displayName,
      'title': title,
      'deck': deck,
    });
  }

  Future<void> connectAndCreateSessionAuto({
    required String displayName,
    required String title,
    required String deck,
  }) async {
    await _connectWithCandidates(
      displayName: displayName,
      sessionCode: null,
      action: () {
        _send(<String, dynamic>{
          'type': 'create_session',
          'displayName': displayName,
          'title': title,
          'deck': deck,
        });
      },
    );
  }

  Future<void> connectAndJoinSession({
    required String serverUrl,
    required String displayName,
    required String code,
  }) async {
    _lastServerUrl = serverUrl;
    _lastDisplayName = displayName;
    _lastSessionCode = code;
    _lastParticipantId = null;
    final bool connected = await _connect(serverUrl);
    if (!connected) {
      return;
    }
    _send(<String, dynamic>{
      'type': 'join_session',
      'displayName': displayName,
      'code': code,
    });
  }

  Future<void> connectAndJoinSessionAuto({
    required String displayName,
    required String code,
  }) async {
    await _connectWithCandidates(
      displayName: displayName,
      sessionCode: code,
      action: () {
        _send(<String, dynamic>{
          'type': 'join_session',
          'displayName': displayName,
          'code': code,
        });
      },
    );
  }

  Future<void> reconnectToLastSession() async {
    if (!canResume) {
      lastError = 'No saved session to reconnect.';
      notifyListeners();
      return;
    }

    final bool connected = await _connect(_lastServerUrl!);
    if (!connected) {
      return;
    }
    _send(<String, dynamic>{
      'type': 'rejoin_session',
      'displayName': _lastDisplayName,
      'code': _lastSessionCode,
      'participantId': _lastParticipantId,
    });
  }

  Future<void> _connectWithCandidates({
    required String displayName,
    required String? sessionCode,
    required VoidCallback action,
  }) async {
    _lastDisplayName = displayName;
    _lastSessionCode = sessionCode;
    _lastParticipantId = null;

    final List<String> candidates = _serverUrlCandidates();
    for (final String serverUrl in candidates) {
      final bool connected = await _connect(serverUrl);
      if (connected) {
        _lastServerUrl = serverUrl;
        action();
        return;
      }
    }

    lastError =
        'Could not reach a local server automatically. Start the server and '
        'retry. Tried: ${candidates.join(', ')}';
    notifyListeners();
  }

  List<String> _serverUrlCandidates() {
    final String configuredUrl = const String.fromEnvironment(
      'WS_SERVER_URL',
    ).trim();
    final List<String> candidates = <String>[];
    if (configuredUrl.isNotEmpty) {
      candidates.add(configuredUrl);
    }

    if (kIsWeb) {
      candidates.addAll(<String>['ws://localhost:8080', 'ws://127.0.0.1:8080']);
      return candidates.toSet().toList();
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        candidates.addAll(<String>[
          'ws://10.0.2.2:8080',
          'ws://127.0.0.1:8080',
        ]);
        break;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        candidates.addAll(<String>[
          'ws://127.0.0.1:8080',
          'ws://localhost:8080',
        ]);
        break;
      case TargetPlatform.fuchsia:
        candidates.add('ws://127.0.0.1:8080');
        break;
    }

    return candidates.toSet().toList();
  }

  Future<bool> _connect(String serverUrl) async {
    await disconnect();
    isBusy = true;
    lastError = null;
    notifyListeners();
    try {
      final Uri uri = Uri.parse(serverUrl);
      if (uri.scheme != 'ws' && uri.scheme != 'wss') {
        throw FormatException('URL must start with ws:// or wss://');
      }
      _channel = WebSocketChannel.connect(uri);
      // Await the ready future to catch connection-refused errors promptly.
      await _channel!.ready;
      _subscription = _channel!.stream.listen(
        _onMessage,
        onError: (Object error) {
          lastError = _friendlyError(error);
          notifyListeners();
        },
        onDone: () {
          if (session != null) {
            lastError = 'Disconnected from server.';
          }
          notifyListeners();
        },
      );
      return true;
    } catch (error) {
      lastError = _friendlyError(error);
      await disconnect();
      return false;
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  static String _friendlyError(Object error) {
    final String raw = error.toString().toLowerCase();
    if (raw.contains('failed to connect') ||
        raw.contains('connection refused') ||
        raw.contains('websocketexception')) {
      return 'Could not reach the server. Make sure the server is running '
          'and the URL is correct.\n'
          'Web: ws://localhost:8080\n'
          'iOS simulator: ws://127.0.0.1:8080\n'
          'Android emulator: ws://10.0.2.2:8080';
    }
    if (raw.contains('formatexception') || raw.contains('must start with')) {
      return error.toString();
    }
    return 'Connection error. Check the server URL and try again.';
  }

  void _onMessage(dynamic raw) {
    final Map<String, dynamic> payload =
        jsonDecode(raw as String) as Map<String, dynamic>;
    final String type = (payload['type'] ?? '').toString();
    switch (type) {
      case 'joined':
        participantId = payload['participantId']?.toString();
        session = SessionView.fromJson(
          payload['session'] as Map<String, dynamic>,
        );
        _lastParticipantId = participantId;
        _lastSessionCode = session?.code;
        unawaited(_persistResumeState());
        lastError = null;
        break;
      case 'session_updated':
        session = SessionView.fromJson(
          payload['session'] as Map<String, dynamic>,
        );
        lastError = null;
        break;
      case 'session_ended':
        session = null;
        participantId = null;
        unawaited(clearResumeState());
        lastError = (payload['message'] ?? 'Session ended.').toString();
        break;
      case 'error':
        lastError = (payload['message'] ?? 'Unknown server error').toString();
        break;
      default:
        break;
    }
    notifyListeners();
  }

  void startVoting() => _sendAction('start_voting');
  void revealVotes() => _sendAction('reveal_votes');
  void resetRound() => _sendAction('reset_round');
  void endSession() => _sendAction('end_session');

  void submitVote(String vote) {
    _send(<String, dynamic>{
      'type': 'submit_vote',
      'participantId': participantId,
      'vote': vote,
    });
  }

  void _sendAction(String type) {
    _send(<String, dynamic>{'type': type, 'participantId': participantId});
  }

  Future<void> disconnect() async {
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
  }

  Future<void> clearResumeState() async {
    _lastServerUrl = null;
    _lastDisplayName = null;
    _lastSessionCode = null;
    _lastParticipantId = null;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefServerUrl);
    await prefs.remove(_prefDisplayName);
    await prefs.remove(_prefSessionCode);
    await prefs.remove(_prefParticipantId);
  }

  Future<void> _persistResumeState() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (_lastServerUrl != null) {
      await prefs.setString(_prefServerUrl, _lastServerUrl!);
    }
    if (_lastDisplayName != null) {
      await prefs.setString(_prefDisplayName, _lastDisplayName!);
    }
    if (_lastSessionCode != null) {
      await prefs.setString(_prefSessionCode, _lastSessionCode!);
    }
    if (_lastParticipantId != null) {
      await prefs.setString(_prefParticipantId, _lastParticipantId!);
    }
  }

  void _send(Map<String, dynamic> payload) {
    if (_channel == null) {
      lastError = 'Not connected.';
      notifyListeners();
      return;
    }
    _channel!.sink.add(jsonEncode(payload));
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}

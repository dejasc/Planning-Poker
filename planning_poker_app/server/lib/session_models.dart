import 'package:web_socket_channel/web_socket_channel.dart';

const List<String> fibonacciDeck = <String>[
  '0',
  '1',
  '2',
  '3',
  '5',
  '8',
  '13',
  '21',
  '?',
];
const List<String> tshirtDeck = <String>['XS', 'S', 'M', 'L', 'XL', 'XXL', '?'];

class Participant {
  Participant({
    required this.id,
    required this.name,
    required this.isHost,
    this.connected = true,
  });

  final String id;
  String name;
  bool isHost;
  bool connected;
}

class Session {
  Session({
    required this.id,
    required this.code,
    required this.hostId,
    required this.deck,
    required this.title,
    DateTime? createdAt,
  }) : createdAt = createdAt?.toUtc() ?? DateTime.now().toUtc();

  final String id;
  final String code;
  String hostId;
  final String deck;
  final String title;
  final DateTime createdAt;
  final Map<String, Participant> participants = <String, Participant>{};
  final Map<String, String> votes = <String, String>{};
  String status = 'waiting';

  bool get isRevealed => status == 'revealed';
}

class ConnectionContext {
  ConnectionContext({
    required this.socket,
    required this.participantId,
    required this.sessionId,
  });

  final WebSocketChannel socket;
  final String participantId;
  final String sessionId;
}

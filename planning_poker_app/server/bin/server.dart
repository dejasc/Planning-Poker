import 'dart:io';

import 'package:server/planning_poker_server.dart';

Future<void> main(List<String> arguments) async {
  final int port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final String? persistenceFilePath = Platform.environment['PERSISTENCE_FILE'];
  final int retentionHours =
      int.tryParse(Platform.environment['SESSION_RETENTION_HOURS'] ?? '') ?? 24;
  final PlanningPokerServer app = PlanningPokerServer(
    persistenceFilePath: persistenceFilePath,
    retentionWindow: Duration(hours: retentionHours),
  );
  final HttpServer server = await app.start(port: port);
  stdout.writeln(
    'Planning Poker server listening on ws://${server.address.host}:${server.port}',
  );
}

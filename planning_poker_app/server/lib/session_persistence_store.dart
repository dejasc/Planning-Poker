import 'dart:convert';
import 'dart:io';

import 'package:server/persistence_models.dart';
import 'package:server/session_models.dart';

class SessionPersistenceStore {
  SessionPersistenceStore({
    required this.persistenceFilePath,
    required this.retentionWindow,
  });

  final String persistenceFilePath;
  final Duration retentionWindow;

  Future<List<SessionSnapshot>> load() async {
    final File file = File(persistenceFilePath);
    if (!await file.exists()) {
      return <SessionSnapshot>[];
    }

    try {
      final String raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return <SessionSnapshot>[];
      }

      final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
      final PersistentStorePayload payload = PersistentStorePayload.fromJson(
        json,
      );
      return payload.sessions
          .where((SessionSnapshot snapshot) => !_isExpired(snapshot.createdAt))
          .toList();
    } catch (_) {
      // If persistence is unreadable, boot with a clean state.
      return <SessionSnapshot>[];
    }
  }

  Future<void> save(Iterable<Session> sessions) async {
    try {
      final Directory dir = File(persistenceFilePath).parent;
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final List<SessionSnapshot> snapshots = sessions
          .map(
            (Session session) => SessionSnapshot(
              id: session.id,
              code: session.code,
              hostId: session.hostId,
              deck: session.deck,
              title: session.title,
              createdAt: session.createdAt,
              status: session.status,
              participants: session.participants.values
                  .map(
                    (Participant participant) => ParticipantSnapshot(
                      id: participant.id,
                      name: participant.name,
                      isHost: participant.isHost,
                      connected: participant.connected,
                    ),
                  )
                  .toList(),
              votes: Map<String, String>.from(session.votes),
            ),
          )
          .toList();

      final PersistentStorePayload payload = PersistentStorePayload(
        sessions: snapshots,
      );

      final File file = File(persistenceFilePath);
      await file.writeAsString(jsonEncode(payload.toJson()), flush: true);
    } catch (_) {
      // Persistence failures should not crash active sessions.
    }
  }

  bool _isExpired(DateTime createdAt) {
    final DateTime now = DateTime.now().toUtc();
    return now.difference(createdAt) > retentionWindow;
  }
}

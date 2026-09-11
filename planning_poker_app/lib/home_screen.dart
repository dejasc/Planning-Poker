import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:planning_poker_app/models.dart';
import 'package:planning_poker_app/planning_poker_client.dart';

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

class PlanningPokerHome extends StatefulWidget {
  const PlanningPokerHome({super.key});

  @override
  State<PlanningPokerHome> createState() => _PlanningPokerHomeState();
}

class _PlanningPokerHomeState extends State<PlanningPokerHome> {
  final TextEditingController _displayNameController = TextEditingController();
  final TextEditingController _sessionTitleController = TextEditingController(
    text: 'Sprint Planning',
  );
  final TextEditingController _sessionCodeController = TextEditingController();

  final PlanningPokerClient _client = PlanningPokerClient();

  SessionView? _session;
  String? _participantId;
  String? _error;
  String _deck = 'fibonacci';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _client.addListener(_onClientEvent);
    unawaited(_client.loadResumeData());
  }

  @override
  void dispose() {
    _client.removeListener(_onClientEvent);
    _client.dispose();
    _displayNameController.dispose();
    _sessionTitleController.dispose();
    _sessionCodeController.dispose();
    super.dispose();
  }

  void _onClientEvent() {
    setState(() {
      _error = _client.lastError;
      _participantId = _client.participantId;
      _session = _client.session;
      _busy = _client.isBusy;
    });
  }

  bool get _isInSession => _session != null && _participantId != null;
  bool get _isHost => _session != null && _participantId == _session!.hostId;

  String? get _myVote => _session?.participants
      .firstWhereOrNull((ParticipantView p) => p.id == _participantId)
      ?.vote;

  List<String> get _activeDeck =>
      _session?.deck == 'tshirt' ? tshirtDeck : fibonacciDeck;

  Future<void> _createSession() async {
    final String displayName = _displayNameController.text.trim();
    if (displayName.isEmpty) {
      setState(() => _error = 'Display name is required.');
      return;
    }
    await _client.connectAndCreateSessionAuto(
      displayName: displayName,
      title: _sessionTitleController.text.trim(),
      deck: _deck,
    );
  }

  Future<void> _joinSession() async {
    final String displayName = _displayNameController.text.trim();
    final String code = _sessionCodeController.text.trim().toUpperCase();
    if (displayName.isEmpty || code.isEmpty) {
      setState(() => _error = 'Display name and session code are required.');
      return;
    }
    await _client.connectAndJoinSessionAuto(
      displayName: displayName,
      code: code,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Planning Poker')),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool wide = constraints.maxWidth >= 920;
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: _isInSession
                    ? _buildSessionView(context, wide)
                    : _buildEntryView(context, wide),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Entry view ─────────────────────────────────────────────────────────────

  Widget _buildEntryView(BuildContext context, bool wide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _ConnectionCard(
          displayNameController: _displayNameController,
          busy: _busy,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Start a session',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _sessionTitleController,
                  decoration: const InputDecoration(
                    labelText: 'Session title (host)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _deck,
                  decoration: const InputDecoration(
                    labelText: 'Scoring options',
                  ),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(
                      value: 'fibonacci',
                      child: Text('Fibonacci Deck'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'tshirt',
                      child: Text('T-Shirt Deck'),
                    ),
                  ],
                  onChanged: (String? value) {
                    if (value != null) setState(() => _deck = value);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _sessionCodeController,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 6,
                  decoration: const InputDecoration(labelText: 'Session code'),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    FilledButton(
                      onPressed: _busy ? null : _createSession,
                      child: const Text('Create Session as Host'),
                    ),
                    FilledButton.tonal(
                      onPressed: _busy ? null : _joinSession,
                      child: const Text('Join Session as Participant'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          _ErrorText(message: _error!),
        ],
        if (_client.canResume) ...<Widget>[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _client.reconnectToLastSession,
            icon: const Icon(Icons.refresh),
            label: const Text('Reconnect to Last Session'),
          ),
        ],
      ],
    );
  }

  // ── Session view ────────────────────────────────────────────────────────────

  Widget _buildSessionView(BuildContext context, bool wide) {
    final SessionView session = _session!;
    final bool revealed = session.status == 'revealed';
    final bool voting = session.status == 'voting';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                session.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            TextButton(
              onPressed: () {
                _client.disconnect();
                unawaited(_client.clearResumeState());
                setState(() {
                  _session = null;
                  _participantId = null;
                });
              },
              child: const Text('Leave'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 320,
                child: _ParticipantsCard(session: session, revealed: revealed),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _VotingCard(
                  session: session,
                  revealed: revealed,
                  voting: voting,
                  activeDeck: _activeDeck,
                  myVote: _myVote,
                  isHost: _isHost,
                  client: _client,
                ),
              ),
            ],
          )
        else
          Column(
            children: <Widget>[
              _ParticipantsCard(session: session, revealed: revealed),
              const SizedBox(height: 16),
              _VotingCard(
                session: session,
                revealed: revealed,
                voting: voting,
                activeDeck: _activeDeck,
                myVote: _myVote,
                isHost: _isHost,
                client: _client,
              ),
            ],
          ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          _ErrorText(message: _error!),
        ],
      ],
    );
  }
}

// ── Shared small widgets ──────────────────────────────────────────────────────

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({
    required this.displayNameController,
    required this.busy,
  });

  final TextEditingController displayNameController;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Host creates a session. Participants join with the code. Host controls reveal.',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: displayNameController,
              decoration: const InputDecoration(
                labelText: 'Display name',
                helperText:
                    'Server URL is detected automatically in the background.',
              ),
            ),
            if (busy) ...<Widget>[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }
}

class _ParticipantsCard extends StatelessWidget {
  const _ParticipantsCard({required this.session, required this.revealed});

  final SessionView session;
  final bool revealed;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Participants', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            ...session.participants.map((ParticipantView participant) {
              final String voteLabel = revealed
                  ? (participant.vote ?? '-')
                  : (participant.hasVoted ? 'Voted' : 'Waiting');
              final String role = participant.isHost ? 'Host' : 'Participant';
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(participant.isHost ? Icons.shield : Icons.person),
                title: Text(participant.name),
                subtitle: Text(
                  participant.connected ? role : '$role (offline)',
                ),
                trailing: Text(voteLabel),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _VotingCard extends StatelessWidget {
  const _VotingCard({
    required this.session,
    required this.revealed,
    required this.voting,
    required this.activeDeck,
    required this.myVote,
    required this.isHost,
    required this.client,
  });

  final SessionView session;
  final bool revealed;
  final bool voting;
  final List<String> activeDeck;
  final String? myVote;
  final bool isHost;
  final PlanningPokerClient client;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Voting', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('Deck: ${session.deck == 'tshirt' ? 'T-Shirt' : 'Fibonacci'}'),
            Text('Session code: ${session.code}'),
            Text('Status: ${session.status.toUpperCase()}'),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: activeDeck.map((String cardValue) {
                return ChoiceChip(
                  label: Text(cardValue),
                  selected: myVote == cardValue,
                  onSelected: (!voting || revealed)
                      ? null
                      : (_) => client.submitVote(cardValue),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text(
              myVote == null
                  ? 'Your vote: not submitted'
                  : 'Your vote: $myVote',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Votes submitted: '
              '${session.participants.where((ParticipantView p) => p.hasVoted).length}'
              '/${session.participants.length}',
            ),
            const SizedBox(height: 16),
            if (isHost)
              _HostControls(
                session: session,
                voting: voting,
                revealed: revealed,
                client: client,
              )
            else
              Text(
                revealed
                    ? 'Waiting for host to reset round.'
                    : 'Only host can reveal votes.',
              ),
            if (revealed) ...<Widget>[
              const SizedBox(height: 20),
              _ResultsSummary(participants: session.participants),
            ],
          ],
        ),
      ),
    );
  }
}

class _HostControls extends StatelessWidget {
  const _HostControls({
    required this.session,
    required this.voting,
    required this.revealed,
    required this.client,
  });

  final SessionView session;
  final bool voting;
  final bool revealed;
  final PlanningPokerClient client;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        OutlinedButton(
          onPressed: session.status == 'waiting' ? client.startVoting : null,
          child: const Text('Start Voting'),
        ),
        FilledButton(
          onPressed: voting ? client.revealVotes : null,
          child: const Text('Reveal Votes'),
        ),
        FilledButton.tonal(
          onPressed: revealed ? client.resetRound : null,
          child: const Text('Reset Round'),
        ),
        TextButton(
          onPressed: client.endSession,
          child: const Text('End Session'),
        ),
      ],
    );
  }
}

class _ResultsSummary extends StatelessWidget {
  const _ResultsSummary({required this.participants});

  final List<ParticipantView> participants;

  @override
  Widget build(BuildContext context) {
    final Map<String, int> grouped = <String, int>{};
    for (final ParticipantView participant in participants) {
      final String vote = participant.vote ?? '-';
      grouped[vote] = (grouped[vote] ?? 0) + 1;
    }
    final List<MapEntry<String, int>> entries = grouped.entries.toList()
      ..sort(
        (MapEntry<String, int> a, MapEntry<String, int> b) =>
            b.value.compareTo(a.value),
      );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Results', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        ...entries.map((MapEntry<String, int> entry) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                SizedBox(width: 80, child: Text(entry.key)),
                Expanded(
                  child: LinearProgressIndicator(
                    value: participants.isEmpty
                        ? 0
                        : entry.value / participants.length,
                  ),
                ),
                const SizedBox(width: 8),
                Text('${entry.value}'),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    );
  }
}

import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:planning_poker_app/models.dart';
import 'package:planning_poker_app/planning_poker_client.dart';
import 'package:planning_poker_app/widgets/playing_card.dart';
import 'package:planning_poker_app/widgets/tshirt_card.dart';
import 'package:planning_poker_app/widgets/vote_choice_chip.dart';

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

class PlanningScreen extends StatelessWidget {
  const PlanningScreen({
    required this.session,
    required this.participantId,
    required this.client,
    required this.usePlayingCardStyle,
    required this.useTShirtStyle,
    required this.onLeave,
    super.key,
  });

  final SessionView session;
  final String participantId;
  final PlanningPokerClient client;
  final bool usePlayingCardStyle;
  final bool useTShirtStyle;
  final VoidCallback onLeave;

  String? get _myVote => session.participants
      .firstWhereOrNull((ParticipantView p) => p.id == participantId)
      ?.vote;

  bool get _isHost => participantId == session.hostId;

  List<String> get _activeDeck =>
      session.deck == 'tshirt' ? tshirtDeck : fibonacciDeck;

  @override
  Widget build(BuildContext context) {
    final bool revealed = session.status == 'revealed';
    final bool voting = session.status == 'voting';

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= 920;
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
                TextButton(onPressed: onLeave, child: const Text('Leave')),
              ],
            ),
            const SizedBox(height: 12),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 320,
                    child: _ParticipantsCard(
                      session: session,
                      revealed: revealed,
                    ),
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
                      client: client,
                      usePlayingCardStyle: usePlayingCardStyle,
                      useTShirtStyle: useTShirtStyle,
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
                    client: client,
                    usePlayingCardStyle: usePlayingCardStyle,
                    useTShirtStyle: useTShirtStyle,
                  ),
                ],
              ),
          ],
        );
      },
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

class _VotingCard extends StatefulWidget {
  const _VotingCard({
    required this.session,
    required this.revealed,
    required this.voting,
    required this.activeDeck,
    required this.myVote,
    required this.isHost,
    required this.client,
    required this.usePlayingCardStyle,
    required this.useTShirtStyle,
  });

  final SessionView session;
  final bool revealed;
  final bool voting;
  final List<String> activeDeck;
  final String? myVote;
  final bool isHost;
  final PlanningPokerClient client;
  final bool usePlayingCardStyle;
  final bool useTShirtStyle;

  @override
  State<_VotingCard> createState() => _VotingCardState();
}

class _VotingCardState extends State<_VotingCard> {
  static const List<String> _suits = <String>['♠', '♥', '♦', '♣'];

  final math.Random _random = math.Random();
  Map<String, String> _suitByValue = <String, String>{};

  @override
  void initState() {
    super.initState();
    _randomizeSuits(widget.activeDeck);
  }

  @override
  void didUpdateWidget(covariant _VotingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.deck != widget.session.deck) {
      _randomizeSuits(widget.activeDeck);
    }
  }

  void _randomizeSuits(List<String> cardValues) {
    final List<String> shuffledSuits = List<String>.from(_suits)
      ..shuffle(_random);
    _suitByValue = <String, String>{
      for (int index = 0; index < cardValues.length; index++)
        cardValues[index]: shuffledSuits[index % shuffledSuits.length],
    };
  }

  @override
  Widget build(BuildContext context) {
    final SessionView session = widget.session;
    final bool revealed = widget.revealed;
    final bool voting = widget.voting;
    final TextStyle codeStyle = Theme.of(context).textTheme.bodyMedium!;
    final bool useDeckStyle = session.deck == 'tshirt'
        ? widget.useTShirtStyle
        : widget.usePlayingCardStyle;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Voting', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('Deck: ${session.deck == 'tshirt' ? 'T-Shirt' : 'Fibonacci'}'),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                const Text('Session code: '),
                Expanded(
                  child: SelectableText(
                    session.code,
                    style: codeStyle.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: session.code));
                    if (!context.mounted) {
                      return;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Session code copied')),
                    );
                  },
                  child: Text('Copy code', style: codeStyle),
                ),
              ],
            ),
            Text('Status: ${session.status.toUpperCase()}'),
            const SizedBox(height: 16),
            if (useDeckStyle)
              SizedBox(
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (
                        int index = 0;
                        index < widget.activeDeck.length;
                        index++
                      )
                        Padding(
                          padding: EdgeInsets.only(
                            right: index == widget.activeDeck.length - 1
                                ? 0
                                : session.deck == 'tshirt'
                                ? 0
                                : 10,
                          ),
                          child: session.deck == 'tshirt'
                              ? TShirtCard(
                                  value: widget.activeDeck[index],
                                  selected:
                                      widget.myVote == widget.activeDeck[index],
                                  enabled: voting && !revealed,
                                  onTap: () => widget.client.submitVote(
                                    widget.activeDeck[index],
                                  ),
                                )
                              : PlayingCard(
                                  value: widget.activeDeck[index],
                                  suit:
                                      _suitByValue[widget.activeDeck[index]] ??
                                      _suits.first,
                                  selected:
                                      widget.myVote == widget.activeDeck[index],
                                  enabled: voting && !revealed,
                                  onTap: () => widget.client.submitVote(
                                    widget.activeDeck[index],
                                  ),
                                ),
                        ),
                    ],
                  ),
                ),
              )
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: widget.activeDeck.map((String cardValue) {
                  final bool canVote = voting && !revealed;
                  return VoteChoiceChip(
                    value: cardValue,
                    selected: widget.myVote == cardValue,
                    enabled: canVote,
                    onTap: () => widget.client.submitVote(cardValue),
                  );
                }).toList(),
              ),
            const SizedBox(height: 16),
            Text(
              widget.myVote == null
                  ? 'Your vote: not submitted'
                  : 'Your vote: ${widget.myVote}',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Votes submitted: '
              '${session.participants.where((ParticipantView p) => p.hasVoted).length}'
              '/${session.participants.length}',
            ),
            const SizedBox(height: 16),
            if (widget.isHost)
              _HostControls(
                session: session,
                voting: voting,
                revealed: revealed,
                client: widget.client,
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

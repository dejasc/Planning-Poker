import 'dart:async';

import 'package:flutter/material.dart';
import 'package:planning_poker_app/models.dart';
import 'package:planning_poker_app/planning_poker_client.dart';
import 'package:planning_poker_app/planning_screen.dart';
import 'package:planning_poker_app/widgets/settings_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PlanningPokerHome extends StatefulWidget {
  const PlanningPokerHome({
    required this.isDarkMode,
    required this.onDarkModeChanged,
    super.key,
  });

  final bool isDarkMode;
  final ValueChanged<bool> onDarkModeChanged;

  @override
  State<PlanningPokerHome> createState() => _PlanningPokerHomeState();
}

class _PlanningPokerHomeState extends State<PlanningPokerHome> {
  static const String _playingCardStylePreference =
      'playing_card_style_enabled';
  static const String _tshirtStylePreference = 'tshirt_style_enabled';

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
  bool _usePlayingCardStyle = true;
  bool _useTShirtStyle = true;

  @override
  void initState() {
    super.initState();
    _client.addListener(_onClientEvent);
    unawaited(_client.loadResumeData());
    unawaited(_loadSettings());
  }

  Future<void> _loadSettings() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    if (!mounted) {
      return;
    }
    setState(() {
      _usePlayingCardStyle =
          preferences.getBool(_playingCardStylePreference) ?? true;
      _useTShirtStyle = preferences.getBool(_tshirtStylePreference) ?? true;
    });
  }

  void _setPlayingCardStyle(bool value) {
    setState(() => _usePlayingCardStyle = value);
    unawaited(_savePlayingCardStyle(value));
  }

  Future<void> _savePlayingCardStyle(bool value) async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_playingCardStylePreference, value);
  }

  void _setTShirtStyle(bool value) {
    setState(() => _useTShirtStyle = value);
    unawaited(_saveTShirtStyle(value));
  }

  Future<void> _saveTShirtStyle(bool value) async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_tshirtStylePreference, value);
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

  void _leaveSession() {
    _client.disconnect();
    unawaited(_client.clearResumeState());
    setState(() {
      _session = null;
      _participantId = null;
    });
  }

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
      appBar: AppBar(
        title: const Text('Planning Poker'),
        actions: <Widget>[
          SettingsButton(
            isDarkMode: widget.isDarkMode,
            onDarkModeChanged: widget.onDarkModeChanged,
            usePlayingCardStyle: _usePlayingCardStyle,
            onPlayingCardStyleChanged: _setPlayingCardStyle,
            useTShirtStyle: _useTShirtStyle,
            onTShirtStyleChanged: _setTShirtStyle,
            showPlayingCardStyle: !_isInSession || _session?.deck != 'tshirt',
            showTShirtStyle: !_isInSession || _session?.deck == 'tshirt',
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool wide = constraints.maxWidth >= 920;
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: _isInSession
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          PlanningScreen(
                            session: _session!,
                            participantId: _participantId!,
                            client: _client,
                            usePlayingCardStyle: _usePlayingCardStyle,
                            useTShirtStyle: _useTShirtStyle,
                            onLeave: _leaveSession,
                          ),
                          if (_error != null) ...<Widget>[
                            const SizedBox(height: 12),
                            _ErrorText(message: _error!),
                          ],
                        ],
                      )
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

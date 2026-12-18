import 'dart:math' as math;

import 'package:flutter/material.dart';

final ColorScheme playingCardColors = ColorScheme.fromSeed(
  seedColor: const Color(0xFF116D6E),
);

class PlayingCard extends StatelessWidget {
  const PlayingCard({
    required this.value,
    required this.suit,
    required this.selected,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String value;
  final String suit;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  bool get _isRed => suit == '♥' || suit == '♦';

  String get _suitName {
    switch (suit) {
      case '♥':
        return 'hearts';
      case '♦':
        return 'diamonds';
      case '♣':
        return 'clubs';
      default:
        return 'spades';
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep the cards on their existing light palette, even when the app uses
    // dark mode. Suits and card surfaces are decorative and should not change.
    final ColorScheme colors = playingCardColors;
    final Color suitColor = _isRed ? colors.error : colors.onSurface;

    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: '$value of $_suitName',
      child: Opacity(
        opacity: enabled || selected ? 1 : 0.6,
        child: SizedBox(
          width: 76,
          height: 108,
          child: Material(
            color: selected ? colors.primaryContainer : colors.surface,
            elevation: selected ? 4 : 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: selected ? colors.primary : colors.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? onTap : null,
              child: Stack(
                children: <Widget>[
                  Positioned(
                    top: 8,
                    left: 8,
                    child: _PlayingCardCorner(value: value, color: suitColor),
                  ),
                  Center(
                    child: Text(
                      suit,
                      style: TextStyle(
                        color: suitColor,
                        fontSize: 36,
                        height: 1,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Transform.rotate(
                      angle: math.pi,
                      child: _PlayingCardCorner(value: value, color: suitColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayingCardCorner extends StatelessWidget {
  const _PlayingCardCorner({required this.value, required this.color});

  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 17,
            fontWeight: FontWeight.bold,
            height: 1,
          ),
        ),
      ],
    );
  }
}

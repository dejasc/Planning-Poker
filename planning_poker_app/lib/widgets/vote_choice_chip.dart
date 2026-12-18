import 'package:flutter/material.dart';
import 'package:planning_poker_app/widgets/playing_card.dart';

class VoteChoiceChip extends StatelessWidget {
  const VoteChoiceChip({
    required this.value,
    required this.selected,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String value;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme themeColors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Transform.scale(
        scale: 1.35,
        child: SizedBox(
          width: 48,
          height: 48,
          child: ChoiceChip(
            label: SizedBox(
              width: double.infinity,
              child: Text(value, textAlign: TextAlign.center),
            ),
            labelPadding: EdgeInsets.zero,
            padding: EdgeInsets.zero,
            showCheckmark: false,
            selected: selected,
            selectedColor: playingCardColors.primaryContainer,
            labelStyle: TextStyle(
              color: selected
                  ? playingCardColors.onSurface
                  : themeColors.onSurface,
            ),
            side: BorderSide(
              color: selected
                  ? playingCardColors.primary
                  : themeColors.outlineVariant,
              width: selected ? 2 : 1,
            ),
            onSelected: enabled ? (_) => onTap() : null,
          ),
        ),
      ),
    );
  }
}

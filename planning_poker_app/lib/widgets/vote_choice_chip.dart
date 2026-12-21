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
    const double boxWidth = 48;
    final BorderSide border = BorderSide(
      color: selected ? playingCardColors.primary : themeColors.outlineVariant,
      width: selected ? 2 : 1,
    );
    final Color backgroundColor = selected
        ? playingCardColors.primaryContainer
        : themeColors.surface;
    final Color textColor = selected
        ? playingCardColors.onSurface
        : themeColors.onSurface;

    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: 'Vote $value',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Transform.scale(
          scale: 1.35,
          child: SizedBox(
            width: boxWidth,
            child: AspectRatio(
              aspectRatio: 1,
              child: Opacity(
                opacity: enabled ? 1 : 0.45,
                child: Material(
                  color: backgroundColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: border,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: enabled ? onTap : null,
                    customBorder: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: border,
                    ),
                    child: Center(
                      child: Text(
                        value,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: textColor),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

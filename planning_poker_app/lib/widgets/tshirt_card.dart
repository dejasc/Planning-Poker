import 'package:flutter/material.dart';
import 'package:planning_poker_app/widgets/playing_card.dart';

class TShirtCard extends StatelessWidget {
  const TShirtCard({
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
    final Color fillColor = selected
        ? playingCardColors.primaryContainer
        : playingCardColors.surface;
    final Color borderColor = selected
        ? playingCardColors.primary
        : playingCardColors.outlineVariant;
    final Color textColor = playingCardColors.onSurface;

    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: 'T-shirt size $value',
      child: Opacity(
        opacity: enabled || selected ? 1 : 0.6,
        child: SizedBox(
          width: 96,
          height: 108,
          child: CustomPaint(
            painter: _TShirtPainter(
              fillColor: fillColor,
              borderColor: borderColor,
              borderWidth: selected ? 3 : 2,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: enabled ? onTap : null,
                child: Center(
                  child: Text(
                    value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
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

class _TShirtPainter extends CustomPainter {
  const _TShirtPainter({
    required this.fillColor,
    required this.borderColor,
    required this.borderWidth,
  });

  final Color fillColor;
  final Color borderColor;
  final double borderWidth;

  Path _shirtPath(Size size) {
    final double width = size.width;
    final double height = size.height;
    final Path path = Path()
      ..moveTo(width * 0.35, height * 0.08)
      ..lineTo(width * 0.43, height * 0.16)
      ..quadraticBezierTo(
        width * 0.5,
        height * 0.22,
        width * 0.57,
        height * 0.16,
      )
      ..lineTo(width * 0.65, height * 0.08)
      ..lineTo(width * 0.96, height * 0.28)
      ..lineTo(width * 0.82, height * 0.47)
      ..lineTo(width * 0.69, height * 0.39)
      ..lineTo(width * 0.69, height * 0.92)
      ..quadraticBezierTo(
        width * 0.5,
        height * 0.97,
        width * 0.31,
        height * 0.92,
      )
      ..lineTo(width * 0.31, height * 0.39)
      ..lineTo(width * 0.18, height * 0.47)
      ..lineTo(width * 0.04, height * 0.28)
      ..close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = _shirtPath(size);
    canvas.drawPath(
      path,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TShirtPainter oldDelegate) {
    return fillColor != oldDelegate.fillColor ||
        borderColor != oldDelegate.borderColor ||
        borderWidth != oldDelegate.borderWidth;
  }
}

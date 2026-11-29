import 'package:material_ui/material_ui.dart';

/// A year's bar in a chart of years: filled, or outlined with dashes for a
/// year that isn't over ("so far").
class YearBar extends StatelessWidget {
  const YearBar({
    required this.width,
    required this.color,
    this.outlined = false,
    super.key,
  });

  final double width;
  final Color color;
  final bool outlined;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: 14,
    child: CustomPaint(
      painter: _Bar(color: color, outlined: outlined),
    ),
  );
}

/// A rounded bar, filled, or outlined with dashes.
class _Bar extends CustomPainter {
  const _Bar({required this.color, required this.outlined});

  final Color color;
  final bool outlined;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(3),
    );
    if (!outlined) {
      canvas.drawRRect(rect, Paint()..color = color);
      return;
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()..addRRect(rect.deflate(0.6));
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Bar old) =>
      old.color != color || old.outlined != outlined;
}

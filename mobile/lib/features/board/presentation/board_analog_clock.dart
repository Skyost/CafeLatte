import 'dart:math' as math;

import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show DateFormat;

/// A local-time dial with quarter-hour numerals and an optional second hand.
class BoardAnalogClock extends StatelessWidget {
  /// Draws the same face at preview and projection sizes.
  const BoardAnalogClock({super.key, required this.now, required this.seconds, required this.diameter});

  /// Time supplied by the board's shared ticker.
  final DateTime now;

  /// Shows the second hand and includes seconds in the accessible time.
  final bool seconds;

  /// Preferred size before the board fits the content to the card.
  final double diameter;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: DateFormat(seconds ? 'HH:mm:ss' : 'HH:mm', 'fr_FR').format(now),
    child: CustomPaint(size: Size.square(diameter), painter: _ClockFace(now, seconds)),
  );
}

/// Draws in a 100-unit square so marks and hands keep their proportions.
class _ClockFace extends CustomPainter {
  const _ClockFace(this.now, this.seconds);
  final DateTime now;
  final bool seconds;

  @override
  void paint(Canvas canvas, Size size) {
    const Color ink = boardGreen;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 100);
    final Paint paint = Paint()..color = ink;
    canvas.drawCircle(Offset.zero, 48, paint);
    canvas.drawCircle(Offset.zero, 47, paint..color = LattePalette.light.page);
    for (int tick = 0; tick < 60; tick++) {
      final bool hour = tick % 5 == 0;
      paint
        ..color = hour ? ink : LattePalette.light.controlBorder
        ..strokeWidth = hour ? 1.8 : .8;
      canvas.drawLine(const Offset(0, -44), Offset(0, hour ? -39 : -42.5), paint);
      canvas.rotate(math.pi / 30);
    }
    for (final (String numeral, Offset point) in [('12', const Offset(0, -31)), ('3', const Offset(32, 0)), ('6', const Offset(0, 32)), ('9', const Offset(-32, 0))]) {
      final TextPainter text = TextPainter(
        text: TextSpan(
          text: numeral,
          style: const TextStyle(color: ink, fontWeight: LatteWeight.semibold, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, point - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
    void hand(double turns, double length, double tail, double width, Color color) {
      canvas.save();
      canvas.rotate(turns * 2 * math.pi);
      canvas.drawLine(
        Offset(0, tail),
        Offset(0, -length),
        paint
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }

    final double minute = now.minute + now.second / 60;
    hand((now.hour % 12 + minute / 60) / 12, 23, 3, 3.8, ink);
    hand(minute / 60, 35, 4, 2.4, ink);
    if (seconds) {
      hand(now.second / 60, 38, 8, 1.2, LattePalette.light.roast);
    }
    canvas.drawCircle(Offset.zero, 2.4, paint..color = LattePalette.light.roast);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ClockFace old) => now != old.now || seconds != old.seconds;
}

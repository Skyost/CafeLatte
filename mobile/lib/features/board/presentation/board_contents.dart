import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:qr/qr.dart';

/// Number of days and the words around it, as the countdown shows them.
({String value, String caption, String day})? countdownText(BoardModule module, DateTime now) {
  final DateTime? day = parseDay(module['date']);
  if (day == null) {
    return null;
  }
  final int days = daysUntil(day, now);
  final String event = (module.text).trim();
  return (
    value: days > 0
        ? '$days'
        : days == 0
        ? translations.board.today
        : translations.board.past,
    caption: switch ((days, event.isEmpty)) {
      (<= 0, _) => event,
      (1, true) => translations.board.oneDayLeft,
      (_, true) => translations.board.daysLeft,
      (1, false) => translations.board.oneDayBefore(event: event),
      _ => translations.board.daysBefore(event: event),
    },
    day: DateFormat('EEEE d MMMM', 'fr_FR').format(day),
  );
}

/// Days left before the event chosen by the teacher.
class BoardCountdown extends StatelessWidget {
  /// Creates the countdown of [module] at [now].
  const BoardCountdown({super.key, required this.module, required this.now});

  /// Countdown settings.
  final BoardModule module;

  /// Current time, refreshed by the board.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final ({String value, String caption, String day})? text = countdownText(module, now);
    if (text == null) {
      return const SizedBox.shrink();
    }
    return Column(
      spacing: LatteSpace.xs,
      children: [
        Text(
          text.value,
          style: display.copyWith(fontSize: LatteTextSize.boardClock, color: LattePalette.light.ink),
        ),
        if (text.caption.isNotEmpty)
          Text(
            text.caption,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: LatteTextSize.body, color: LattePalette.light.ink),
          ),
        Text(text.day, style: TextStyle(color: LattePalette.light.vacationMark)),
      ],
    );
  }
}

/// A QR code that opens the chosen address on the students' devices.
class BoardQr extends StatelessWidget {
  /// Creates the code of [module].
  const BoardQr({super.key, required this.module, this.size = 150});

  /// QR code settings.
  final BoardModule module;

  /// Side of the code, quiet zone included.
  final double size;

  @override
  Widget build(BuildContext context) {
    final String? url = module['url'] as String?;
    final Uri? uri = url == null ? null : Uri.tryParse(url);
    if (uri == null || !['http', 'https'].contains(uri.scheme) || uri.host.isEmpty) {
      return const SizedBox.shrink();
    }
    final String caption = (module.text).trim();
    return Column(
      spacing: LatteSpace.sm,
      children: [
        Semantics(
          image: true,
          label: '${translations.board.qr} · ${uri.host}',
          child: CustomPaint(
            size: Size.square(size),
            painter: _QrPainter(QrImage(QrCode.fromData(data: url!, errorCorrectLevel: QrErrorCorrectLevel.M))),
          ),
        ),
        Text(
          caption.isEmpty ? uri.host.replaceFirst(RegExp(r'^www\.'), '') : caption,
          textAlign: TextAlign.center,
          style: TextStyle(color: LattePalette.light.muted),
        ),
      ],
    );
  }
}

/// Paints the dark modules of a QR code on the page color, with a quiet zone of two modules.
class _QrPainter extends CustomPainter {
  _QrPainter(this.image);

  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    const margin = 2;
    final double unit = size.width / (image.moduleCount + margin * 2);
    canvas.drawRect(Offset.zero & size, Paint()..color = LattePalette.light.page);
    final Paint dark = Paint()
      ..color = LattePalette.light.espresso
      ..isAntiAlias = false;
    for (int y = 0; y < image.moduleCount; y++) {
      for (int x = 0; x < image.moduleCount; x++) {
        if (image.isDark(y, x)) {
          canvas.drawRect(Rect.fromLTWH((x + margin) * unit, (y + margin) * unit, unit, unit), dark);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.image != image;
}

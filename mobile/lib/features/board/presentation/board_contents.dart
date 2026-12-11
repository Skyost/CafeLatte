import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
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
      spacing: 4,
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

/// The lesson in progress or the next one, with its content and homework.
class BoardLesson extends StatelessWidget {
  /// Creates the summary of [lesson], or an empty state when the day is over.
  const BoardLesson({super.key, required this.lesson});

  /// Lesson found in the notebook for the current time.
  final ({Entry entry, bool current})? lesson;

  @override
  Widget build(BuildContext context) {
    final Color label = LattePalette.light.crema;
    if (lesson case final lesson?) {
      final Json data = lesson.entry.data;
      final String lessonTitle = (data['lessonTitle'] as String? ?? '').trim();
      final DateTime? end = DateTime.tryParse(data['end'] as String? ?? '')?.toLocal();
      final DateFormat time = DateFormat('HH:mm', 'fr_FR');
      final String when = [
        if (lesson.current) translations.board.lessonNow else translations.board.lessonNext,
        [time.format(lesson.entry.start!), if (end != null) time.format(end)].join(' – '),
        if (data['group'] case final String group when group.isNotEmpty) group,
      ].join(' · ');
      final String content = (data['content'] as String? ?? '').trim();
      final List<String> homework = _homework(data);
      return Column(
        spacing: 4,
        children: [
          Text(
            when,
            textAlign: TextAlign.center,
            style: TextStyle(color: label),
          ),
          Text(
            lessonTitle.isEmpty ? lesson.entry.timetableTitle : lessonTitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: LatteTextSize.headline, fontWeight: LatteWeight.bold, color: LattePalette.light.ink),
          ),
          if (lessonTitle.isNotEmpty) Text(lesson.entry.timetableTitle, style: TextStyle(color: label)),
          if (content.isNotEmpty)
            Text(
              content,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: LattePalette.light.ink),
            ),
          if (homework.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: LatteSpace.xs),
              padding: const EdgeInsets.symmetric(horizontal: LatteSpace.md, vertical: LatteSpace.sm),
              decoration: BoxDecoration(
                color: LattePalette.light.page.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(LatteRadius.sm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    translations.common.homework,
                    style: TextStyle(fontWeight: LatteWeight.semibold, color: label),
                  ),
                  for (final String row in homework) Text('• $row', style: TextStyle(color: LattePalette.light.ink)),
                ],
              ),
            ),
          FButton(
            variant: FButtonVariant.outline,
            size: FButtonSizeVariant.sm,
            mainAxisSize: MainAxisSize.min,
            prefix: const Icon(FLucideIcons.folderOpen),
            onPress: () => Navigator.pop(context, lesson.entry),
            child: Text(translations.common.open),
          ),
        ],
      );
    }
    return Text(
      translations.board.noLesson,
      textAlign: TextAlign.center,
      style: TextStyle(color: label),
    );
  }

  /// Homework rows, from the structured list or the plain-text field of older clients.
  static List<String> _homework(Json data) {
    final List<String> rows = [
      for (final row in (data['assignments'] as List? ?? []).whereType<Map<dynamic, dynamic>>())
        if ((row['text'] as String? ?? '').trim() case final String text when text.isNotEmpty) text,
    ];
    final String plain = (data['homework'] as String? ?? '').trim();
    return rows.isEmpty && plain.isNotEmpty ? [plain] : rows;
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
      spacing: 6,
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

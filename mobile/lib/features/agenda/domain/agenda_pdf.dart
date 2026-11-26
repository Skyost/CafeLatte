import 'dart:typed_data';

import 'package:cafe_latte/design/theme/app_theme.dart' as design;
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

final _ink = PdfColor.fromInt(design.ink.toARGB32());
final _muted = PdfColor.fromInt(design.muted.toARGB32());
final _crema = PdfColor.fromInt(design.crema.toARGB32());
final _foam = PdfColor.fromInt(design.foam.toARGB32());
final _paper = PdfColor.fromInt(design.paper.toARGB32());
final _edge = PdfColor.fromInt(design.edge.toARGB32());
final _caramel = PdfColor.fromInt(design.caramel.toARGB32());

DateTime _day(DateTime date, [int offset = 0]) => DateTime(date.year, date.month, date.day + offset);

String _hours(Entry entry, DateTime date) {
  final clock = DateFormat.Hm('fr_FR');
  final DateTime start = entry.start!;
  final DateTime? end = DateTime.tryParse(entry.data['end'] as String? ?? '')?.toLocal();
  final String from = start.isBefore(_day(date)) ? '00:00' : clock.format(start);
  if (end == null) {
    return from;
  }
  return '$from – ${end.isBefore(_day(date, 1)) ? clock.format(end) : '24:00'}';
}

String _details(Entry e) => [
  e.agendaKind,
  e.data['group'],
  e.data['location'],
  e.timetableNotice,
  if (e.data['hidden'] == true) translations.agenda.hiddenLesson,
].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

/// Elide only the date components shared by the two ends of the week.
String _weekPeriod(DateTime first, DateTime last) {
  final pattern = first.year != last.year
      ? 'd MMMM y'
      : first.month != last.month
      ? 'd MMMM'
      : 'd';
  return '${DateFormat(pattern, 'fr_FR').format(first)}–${DateFormat.yMMMMd('fr_FR').format(last)}';
}

/// Lay out the journal as flowing text so a long lesson can span several sheets.
Iterable<pw.Widget> _dayContent(
  DateTime day,
  List<Entry> entries,
  bool compact,
) sync* {
  if (entries.isEmpty) {
    yield pw.Text(translations.agenda.noEventSentence);
  }
  const pw.FontWeight bold = pw.FontWeight.bold;
  final body = pw.TextStyle(fontSize: compact ? 10 : 10.5, color: _ink);
  for (final (i, entry) in entries.indexed) {
    if (i > 0) {
      yield pw.SizedBox(height: compact ? 4 : 8);
    }
    yield pw.NewPage(freeSpace: compact ? 44 : 56);
    yield pw.Container(
      padding: pw.EdgeInsets.only(
        top: compact ? 4 : 7,
        bottom: compact ? 2 : 4,
      ),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _edge, width: .7)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  entry.title,
                  style: pw.TextStyle(
                    fontSize: compact ? 12 : 14,
                    fontWeight: bold,
                    color: _ink,
                  ),
                ),
                pw.Text(
                  _details(entry),
                  style: pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 6),
          pw.Container(
            color: _foam,
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: pw.Text(
              _hours(entry, day),
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: bold,
                color: _crema,
              ),
            ),
          ),
        ],
      ),
    );
    if (entry.kind == 'lesson') {
      if (entry.data['lessonTitle'] case final String title when title.isNotEmpty) {
        yield pw.Text(
          title,
          style: body.copyWith(fontWeight: bold),
          overflow: pw.TextOverflow.span,
        );
      }
      final String content = lessonBody(entry.data);
      if (content.isNotEmpty) {
        yield pw.Text(content, style: body, overflow: pw.TextOverflow.span);
      }
      for (final (i, task) in courseAssignments(entry.data).indexed) {
        yield pw.SizedBox(height: compact ? 1 : 3);
        yield pw.RichText(
          overflow: pw.TextOverflow.span,
          text: pw.TextSpan(
            style: body,
            children: [
              pw.TextSpan(
                text: i == 0 ? translations.agenda.homeworkLabel : '•   ',
                style: pw.TextStyle(fontWeight: bold, color: _crema),
              ),
              pw.TextSpan(text: task['text'] as String? ?? ''),
              if (task['due'] case final String due when due.isNotEmpty)
                pw.TextSpan(
                  text: '  ·  $due',
                  style: pw.TextStyle(color: _muted),
                ),
            ],
          ),
        );
      }
    }
  }
}

typedef _Schedule = ({DateTime day, List<Entry> entries});

/// Repeat the weekday headings when the chronological columns need another sheet.
Iterable<pw.Widget> _weekContent(
  List<_Schedule> schedule,
  pw.Font display,
  bool compact,
) sync* {
  final List<_Schedule> columns = schedule.where((s) => s.day.weekday <= DateTime.friday || s.entries.isNotEmpty).toList();
  // Only occupied hours take up space, even when each school uses different bell times.
  final List<List<List<Entry>>> byHour = List.generate(
    24,
    (_) => List.generate(columns.length, (_) => <Entry>[]),
  );
  for (final (column, s) in columns.indexed) {
    for (final Entry entry in s.entries) {
      final int hour = entry.start!.isBefore(s.day) ? 0 : entry.start!.hour;
      byHour[hour][column].add(entry);
    }
  }
  final List<List<Entry?>> rows = [
    for (final hour in byHour)
      for (var i = 0; hour.any((cell) => i < cell.length); i++)
        [
          for (final cell in hour)
            if (i < cell.length) cell[i] else null,
        ],
  ];
  final inset = pw.EdgeInsets.symmetric(
    horizontal: compact ? 5 : 7,
    vertical: compact ? 4 : 6,
  );
  const pw.FontWeight bold = pw.FontWeight.bold;
  yield pw.Table(
    defaultColumnWidth: const pw.FlexColumnWidth(),
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.top,
    border: pw.TableBorder.all(color: _edge, width: .5),
    children: [
      pw.TableRow(
        repeat: true,
        decoration: pw.BoxDecoration(
          color: _foam,
          border: pw.Border(bottom: pw.BorderSide(color: _caramel, width: 1)),
        ),
        children: [
          for (final s in columns)
            pw.Padding(
              padding: inset,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    DateFormat.EEEE('fr_FR').format(s.day).toUpperCase(),
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: bold,
                      letterSpacing: 1,
                      color: _muted,
                    ),
                  ),
                  pw.Text(
                    '${s.day.day}',
                    style: pw.TextStyle(
                      font: display,
                      fontSize: compact ? 18 : 20,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      for (final (i, row) in rows.indexed)
        pw.TableRow(
          decoration: i.isOdd ? pw.BoxDecoration(color: _paper) : null,
          children: [
            for (final (column, entry) in row.indexed)
              if (entry != null)
                pw.Padding(
                  padding: inset,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        _hours(entry, columns[column].day),
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: bold,
                          color: _crema,
                        ),
                      ),
                      pw.SizedBox(height: compact ? 1 : 2),
                      pw.Text(
                        entry.title,
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: bold,
                          color: _ink,
                        ),
                      ),
                      pw.SizedBox(height: 1),
                      pw.Text(
                        _details(entry),
                        style: pw.TextStyle(fontSize: 9, color: _muted),
                      ),
                    ],
                  ),
                )
              else
                pw.SizedBox(),
          ],
        ),
    ],
  );
  if (rows.isEmpty) {
    yield pw.Padding(
      padding: inset,
      child: pw.Text(translations.agenda.noEventThisWeek),
    );
  }
}

/// Export the filtered agenda using fonts available offline on the device.
Future<Uint8List> agendaPdf(
  DateTime day,
  bool week,
  List<Entry> visible,
  String? filter,
) async {
  final ByteData regular = await rootBundle.load('assets/fonts/DMSans-Regular.ttf');
  final ByteData bold = await rootBundle.load('assets/fonts/DMSans-SemiBold.ttf');
  final ByteData serif = await rootBundle.load('assets/fonts/DMSerifText-Regular.ttf');
  final ByteData fallback = await rootBundle.load(
    'packages/forui/assets/fonts/inter/Inter.ttf',
  );
  final String signature = await rootBundle.loadString(
    'assets/cafe-latte-signature.svg',
  );
  final DateTime start = _day(day, week ? 1 - day.weekday : 0);
  final List<({DateTime day, List<Entry> entries})> schedule = List.generate(week ? 7 : 1, (i) {
    final DateTime date = _day(start, i);
    final List<Entry> entries = visible.where((e) => !e.deleted && occursOn(e, date)).toList()..sort((a, b) => a.start!.compareTo(b.start!));
    return (day: date, entries: entries);
  });
  final String title = week ? translations.agenda.weekAgenda : translations.agenda.dayAgenda;
  final String date = week ? _weekPeriod(start, schedule.last.day) : DateFormat.yMMMMEEEEd('fr_FR').format(day);
  final String period = date[0].toUpperCase() + date.substring(1);

  pw.Document render(bool compact) {
    final display = pw.Font.ttf(serif);
    final document = pw.Document(
      title: '$title · $period',
      author: translations.common.appName,
      theme: pw.ThemeData.withFont(
        base: pw.Font.ttf(regular),
        bold: pw.Font.ttf(bold),
        fontFallback: [pw.Font.ttf(fallback)],
      ),
    );
    final side = compact ? 27.0 : 35.0;
    document.addPage(
      pw.MultiPage(
        pageFormat: week ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: pw.EdgeInsets.fromLTRB(side, compact ? 22 : 32, side, 17),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 9),
          child: pw.DefaultTextStyle(
            style: pw.TextStyle(fontSize: 8, color: _muted),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('$title  ·  $period'),
                pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}'),
              ],
            ),
          ),
        ),
        build: (_) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      title.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        letterSpacing: 1.4,
                        fontWeight: pw.FontWeight.bold,
                        color: _crema,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      period,
                      style: pw.TextStyle(
                        font: display,
                        fontSize: compact ? 25 : 29,
                        color: _ink,
                      ),
                    ),
                    if (filter != null && filter.isNotEmpty)
                      pw.Text(
                        filter,
                        style: pw.TextStyle(fontSize: 10, color: _muted),
                      ),
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              pw.SvgImage(svg: signature, width: 77, height: 19),
            ],
          ),
          pw.SizedBox(height: compact ? 9 : 15),
          if (week) ..._weekContent(schedule, display, compact) else ..._dayContent(day, schedule.first.entries, compact),
        ],
      ),
    );
    return document;
  }

  final pw.Document document = render(false);
  if (document.document.pdfPageList.pages.length == 2) {
    final pw.Document compact = render(true);
    if (compact.document.pdfPageList.pages.length == 1) {
      return compact.save();
    }
  }
  return document.save();
}

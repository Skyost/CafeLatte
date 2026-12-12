import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart' as design;
import 'package:cafe_latte/features/editor/domain/due_date.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

final PdfColor _ink = PdfColor.fromInt(design.LattePalette.light.ink.toARGB32());
final PdfColor _muted = PdfColor.fromInt(design.LattePalette.light.muted.toARGB32());
final PdfColor _crema = PdfColor.fromInt(design.LattePalette.light.crema.toARGB32());
final PdfColor _foam = PdfColor.fromInt(design.LattePalette.light.foam.toARGB32());
final PdfColor _paper = PdfColor.fromInt(design.LattePalette.light.paper.toARGB32());
final PdfColor _edge = PdfColor.fromInt(design.LattePalette.light.line.toARGB32());
final PdfColor _caramel = PdfColor.fromInt(design.LattePalette.light.caramel.toARGB32());

const pw.FontWeight _bold = pw.FontWeight.bold;

/// Natural line height of Roboto, from its `hhea` metrics.
const double _robotoLineHeight = 1900 / 2048 + 500 / 2048;

/// Natural line height of DM Serif Text, from its `hhea` metrics.
const double _displayLineHeight = 1.371;

/// Factor that the web export applies to the natural line height with the regular spacing.
const double _regularLineHeight = 1.1;

/// Local midnight of [date], moved by [offset] calendar days.
DateTime _day(DateTime date, [int offset = 0]) => DateTime(date.year, date.month, date.day + offset);

/// The entries printed in one column of the agenda.
typedef _Schedule = ({DateTime day, List<Entry> entries});

/// Fonts and artwork embedded in the exported agenda.
class AgendaPdfAssets {
  /// Creates the assets from already loaded fonts and the signature artwork.
  const AgendaPdfAssets({
    required this.regular,
    required this.bold,
    required this.display,
    required this.fallback,
    required this.signature,
  });

  /// Load the fonts bundled with the app, so the export works offline.
  static Future<AgendaPdfAssets> load() async {
    Future<pw.Font> font(String path) async => pw.Font.ttf(await rootBundle.load(path));
    return AgendaPdfAssets(
      regular: await font('assets/fonts/Roboto-Regular.ttf'),
      bold: await font('assets/fonts/Roboto-Medium.ttf'),
      display: await font('assets/fonts/DMSerifText-Regular.ttf'),
      fallback: await font('packages/forui/assets/fonts/inter/Inter.ttf'),
      signature: await rootBundle.loadString('packages/cafe_latte_shared/assets/brand/logo.svg'),
    );
  }

  /// Body text, as in the web export.
  final pw.Font regular;

  /// Bold body text, which the web export draws with Roboto Medium.
  final pw.Font bold;

  /// Serif used for dates.
  final pw.Font display;

  /// Font used for characters that Roboto does not cover.
  final pw.Font fallback;

  /// The Café Latte signature, as SVG.
  final String signature;
}

/// Printable agenda of one day or one week, laid out like the notebook's web export.
///
/// The web export is the reference: `packages/shared/fixtures/agenda-pdf.json` records what it prints, and the
/// tests check that this export prints the same text on the same number of sheets.
class AgendaPdf {
  /// Prepares the agenda of [day], or of the week containing it when [week] is true.
  AgendaPdf({
    required DateTime day,
    required this.week,
    required List<Entry> entries,
    this.filter = '',
    List<DateTime>? weekColumns,
  }) : start = _day(day, week ? 1 - day.weekday : 0) {
    final List<DateTime> dates = weekColumns ?? List.generate(week ? 7 : 1, (index) => _day(start, index));
    _keepWeekColumns = weekColumns != null;
    _schedule = dates.map((date) {
      final List<Entry> printed = entries.where((entry) => !entry.deleted && entry.start != null && occursOn(entry, date)).toList()..sort((a, b) => a.start!.compareTo(b.start!));
      return (day: date, entries: printed);
    }).toList();
  }

  /// Whether the export covers a whole week rather than one day.
  final bool week;

  /// Summary of the agenda filters, printed under the period when not empty.
  final String filter;

  /// The printed day, or the Monday of the printed week.
  final DateTime start;

  /// The entries of each printed day, in start order.
  late final List<_Schedule> _schedule;

  /// Preserve the days selected for the school year even when this particular week is quiet.
  late final bool _keepWeekColumns;

  /// Heading of the document.
  String get title => week ? translations.agenda.weekAgenda : translations.agenda.dayAgenda;

  /// The printed date or date range, capitalised.
  String get period {
    final String date = week ? _weekPeriod(start, _schedule.last.day) : DateFormat.yMMMMEEEEd('fr_FR').format(start);
    return date[0].toUpperCase() + date.substring(1);
  }

  /// Name proposed when saving the document.
  String get fileName => 'cafe-latte-${week ? 'semaine' : 'jour'}-${DateFormat('yyyy-MM-dd').format(start)}.pdf';

  /// The two parts of the footer printed on sheet [page] of [total].
  List<String> footer({required int page, required int total}) => ['$title  ·  $period', '$page / $total'];

  /// Render the document, tightening the spacing only when it saves the second sheet.
  Future<Uint8List> render() async {
    final AgendaPdfAssets assets = await AgendaPdfAssets.load();
    final pw.Document document = _document(compact: false, assets: assets);
    if (document.document.pdfPageList.pages.length == 2) {
      final pw.Document compact = _document(compact: true, assets: assets);
      if (compact.document.pdfPageList.pages.length == 1) {
        return compact.save();
      }
    }
    return document.save();
  }

  /// Lay out the document with the regular or [compact] spacing.
  pw.Document _document({required bool compact, required AgendaPdfAssets assets}) {
    final pw.Document document = pw.Document(
      title: '$title · $period',
      author: translations.common.appName,
      theme:
          pw.ThemeData.withFont(
            base: assets.regular,
            bold: assets.bold,
            fontFallback: [assets.fallback],
          ).copyWith(
            defaultTextStyle: pw.TextStyle(fontSize: compact ? 10 : 10.5, color: _ink),
          ),
    );
    final double side = compact ? 27 : 35;
    document.addPage(
      pw.MultiPage(
        pageFormat: week ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: pw.EdgeInsets.fromLTRB(side, compact ? 22 : 32, side, 17),
        footer: (context) {
          final List<String> parts = footer(page: context.pageNumber, total: context.pagesCount);
          return pw.Container(
            padding: const pw.EdgeInsets.only(top: 9),
            child: pw.DefaultTextStyle(
              style: pw.TextStyle(fontSize: 8, color: _muted),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [pw.Text(parts[0]), pw.Text(parts[1])],
              ),
            ),
          );
        },
        build: (_) => content(compact: compact, assets: assets),
      ),
    );
    return document;
  }

  /// The body of the document, from the heading to the last entry.
  List<pw.Widget> content({required bool compact, required AgendaPdfAssets assets}) => _AgendaLayout(
    agenda: this,
    compact: compact,
    assets: assets,
  ).content();
}

/// Lays out an agenda with one spacing, regular or compact.
class _AgendaLayout {
  /// Prepares the layout of [agenda].
  const _AgendaLayout({
    required this.agenda,
    required this.compact,
    required this.assets,
  });

  /// The printed agenda.
  final AgendaPdf agenda;

  /// Whether to use the tighter spacing that may save a sheet.
  final bool compact;

  /// Fonts and artwork of the document.
  final AgendaPdfAssets assets;

  /// Size of body text.
  double get _bodySize => compact ? 10 : 10.5;

  /// The body of the document, from the heading to the last entry.
  List<pw.Widget> content() => [
    pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              ..._text(
                agenda.title.toUpperCase(),
                style: pw.TextStyle(fontSize: 8.5, letterSpacing: 1.4, fontWeight: _bold, color: _crema),
              ),
              pw.SizedBox(height: 3),
              ..._text(
                agenda.period,
                style: pw.TextStyle(font: assets.display, fontSize: compact ? 25 : 29),
                lineHeight: _displayLineHeight,
              ),
              if (agenda.filter.isNotEmpty) ..._text(agenda.filter, style: pw.TextStyle(fontSize: 10, color: _muted)),
            ],
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2),
          child: pw.SvgImage(svg: assets.signature, width: 77, height: 19),
        ),
      ],
    ),
    pw.SizedBox(height: compact ? 9 : 15),
    if (agenda.week) ..._weekContent() else ..._dayContent(),
  ];

  /// Lay out [text] like pdfmake, which also adds its extra line height below the last line.
  ///
  /// A [flowing] text may continue on the next sheet.
  List<pw.Widget> _text(
    String text, {
    pw.TextStyle style = const pw.TextStyle(),
    double lineHeight = _robotoLineHeight,
    bool flowing = false,
  }) => _spaced(
    pw.TextSpan(text: text, style: style),
    size: style.fontSize,
    lineHeight: lineHeight,
    flowing: flowing,
  );

  /// Lay out [span] like pdfmake, with the extra line height of text of [size] in a font of [lineHeight].
  List<pw.Widget> _spaced(
    pw.TextSpan span, {
    double? size,
    double lineHeight = _robotoLineHeight,
    bool flowing = false,
  }) {
    final double leading = compact ? 0 : (size ?? _bodySize) * lineHeight * (_regularLineHeight - 1);
    return [
      pw.RichText(
        text: pw.TextSpan(
          style: pw.TextStyle(lineSpacing: leading),
          children: [span],
        ),
        overflow: flowing ? pw.TextOverflow.span : null,
      ),
      if (leading > 0) pw.SizedBox(height: leading),
    ];
  }

  /// Lay out the day as flowing text, so a long lesson can span several sheets.
  Iterable<pw.Widget> _dayContent() sync* {
    final List<Entry> entries = agenda._schedule.single.entries;
    if (entries.isEmpty) {
      yield* _text(translations.agenda.noEventSentence, style: pw.TextStyle(color: _muted));
    }
    for (final Entry entry in entries) {
      yield pw.NewPage(freeSpace: compact ? 44 : 56);
      yield pw.Container(
        padding: pw.EdgeInsets.only(top: compact ? 4 : 7, bottom: compact ? 2 : 4),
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
                  ..._text(
                    entry.timetableTitle,
                    style: pw.TextStyle(fontSize: compact ? 12 : 14, fontWeight: _bold),
                  ),
                  ..._text(_details(entry), style: pw.TextStyle(fontSize: 9, color: _muted)),
                ],
              ),
            ),
            pw.SizedBox(width: 6),
            pw.Container(
              color: _foam,
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: pw.Column(
                children: _text(
                  _hours(entry, agenda.start),
                  style: pw.TextStyle(fontSize: 9.5, fontWeight: _bold, color: _crema),
                ),
              ),
            ),
          ],
        ),
      );
      if (entry.data['lessonTitle'] case final String lessonTitle when lessonTitle.isNotEmpty) {
        yield* _text(lessonTitle, style: const pw.TextStyle(fontWeight: _bold), flowing: true);
      }
      if (entry.kind == 'lesson') {
        final String body = lessonBody(entry.data);
        if (body.isNotEmpty) {
          yield* _text(body, flowing: true);
        }
        for (final (int index, Json task) in courseAssignments(entry.data).indexed) {
          yield pw.SizedBox(height: compact ? 1 : 3);
          yield* _spaced(
            pw.TextSpan(
              children: [
                pw.TextSpan(
                  text: index == 0 ? translations.agenda.homeworkLabel : '•   ',
                  style: pw.TextStyle(fontWeight: _bold, color: _crema),
                ),
                pw.TextSpan(text: task['text'] as String? ?? ''),
                if (task['due'] case final String due when due.isNotEmpty)
                  pw.TextSpan(
                    text: '  ·  ${dueLabel(due)}',
                    style: pw.TextStyle(color: _muted),
                  ),
              ],
            ),
            flowing: true,
          );
        }
      }
      yield pw.SizedBox(height: compact ? 4 : 8);
    }
  }

  /// Lay out one chronological column per teaching day, including occupied weekend days.
  Iterable<pw.Widget> _weekContent() sync* {
    final List<_Schedule> columns = [
      for (final (int index, _Schedule day) in agenda._schedule.indexed)
        if (agenda._keepWeekColumns || index < 5 || day.entries.isNotEmpty) day,
    ];
    // Only occupied hours take up space, even when each school uses different bell times.
    final List<List<List<Entry>>> byHour = List.generate(
      24,
      (_) => List.generate(columns.length, (_) => <Entry>[]),
    );
    for (final (int column, _Schedule day) in columns.indexed) {
      for (final Entry entry in day.entries) {
        byHour[entry.start!.isBefore(day.day) ? 0 : entry.start!.hour][column].add(entry);
      }
    }
    final List<List<Entry?>> rows = [
      for (final List<List<Entry>> hour in byHour)
        for (int index = 0; hour.any((cell) => index < cell.length); index++)
          [
            for (final List<Entry> cell in hour)
              if (index < cell.length) cell[index] else null,
          ],
    ];
    final pw.EdgeInsets inset = pw.EdgeInsets.symmetric(
      horizontal: compact ? 5 : 7,
      vertical: compact ? 4 : 6,
    );
    yield pw.Table(
      defaultColumnWidth: const pw.FlexColumnWidth(),
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.full,
      border: pw.TableBorder.all(color: _edge, width: .5),
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: _foam),
          children: [
            for (final _Schedule day in columns)
              // The heading rule is drawn by each cell, as table rows do not paint their own borders.
              pw.Container(
                padding: inset,
                decoration: pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: _caramel)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    ..._text(
                      DateFormat.EEEE('fr_FR').format(day.day).toUpperCase(),
                      style: pw.TextStyle(fontSize: 8, fontWeight: _bold, letterSpacing: 1, color: _muted),
                    ),
                    ..._text(
                      '${day.day.day}',
                      style: pw.TextStyle(font: assets.display, fontSize: compact ? 18 : 20),
                      lineHeight: _displayLineHeight,
                    ),
                  ],
                ),
              ),
          ],
        ),
        for (final (int index, List<Entry?> row) in rows.indexed)
          pw.TableRow(
            decoration: index.isOdd ? pw.BoxDecoration(color: _paper) : null,
            children: [
              for (final (int column, Entry? entry) in row.indexed)
                if (entry == null)
                  pw.SizedBox()
                else
                  pw.Padding(
                    padding: inset,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        ..._text(
                          _hours(entry, columns[column].day),
                          style: pw.TextStyle(fontSize: 9, fontWeight: _bold, color: _crema),
                        ),
                        pw.SizedBox(height: compact ? 1 : 2),
                        ..._text(entry.timetableTitle, style: const pw.TextStyle(fontSize: 11, fontWeight: _bold)),
                        pw.SizedBox(height: 1),
                        ..._text(_details(entry), style: pw.TextStyle(fontSize: 9, color: _muted)),
                      ],
                    ),
                  ),
            ],
          ),
      ],
    );
    if (rows.isEmpty) {
      // Continue the table's frame around the message, as the web export prints it in a merged row.
      yield pw.Container(
        padding: inset,
        decoration: pw.BoxDecoration(
          border: pw.Border(
            left: pw.BorderSide(color: _edge, width: .5),
            right: pw.BorderSide(color: _edge, width: .5),
            bottom: pw.BorderSide(color: _edge, width: .5),
          ),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: _text(translations.agenda.noEventThisWeek, style: pw.TextStyle(color: _muted)),
        ),
      );
    }
  }
}

/// Clip overnight events to the local date printed in this column.
String _hours(Entry entry, DateTime date) {
  final DateFormat clock = DateFormat.Hm('fr_FR');
  final DateTime start = entry.start!;
  final DateTime? end = DateTime.tryParse(entry.data['end'] as String? ?? '')?.toLocal();
  final String from = start.isBefore(_day(date)) ? '00:00' : clock.format(start);
  if (end == null) {
    return from;
  }
  return '$from – ${end.isBefore(_day(date, 1)) ? clock.format(end) : '24:00'}';
}

/// Collect the course types, class, room and any change to the scheduled lesson.
String _details(Entry entry) {
  final List<dynamic> blocks = entry.kind == 'lesson' ? (entry.data['lessonCategories'] as List<dynamic>?) ?? [] : [];
  final String types = blocks.whereType<Map<dynamic, dynamic>>().map((block) => block['name']).whereType<String>().toSet().join(' · ');
  return [
    // The web export names tasks more briefly than the app does.
    if (types.isNotEmpty) types else if (entry.kind == 'task') translations.agenda.printedTask else kinds[entry.kind],
    entry.data['group'],
    entry.data['location'],
    entry.timetableNotice,
    if (entry.hidden) translations.agenda.hiddenLesson,
  ].whereType<String>().where((part) => part.isNotEmpty).join(' · ');
}

/// Elide the date parts shared by both ends of the week, as the web export does.
String _weekPeriod(DateTime first, DateTime last) {
  final DateFormat full = DateFormat.yMMMMd('fr_FR');
  if (first.year != last.year) {
    return '${full.format(first)} – ${full.format(last)}';
  }
  if (first.month != last.month) {
    return '${DateFormat('d MMMM', 'fr_FR').format(first)} – ${full.format(last)}';
  }
  return '${first.day}–${full.format(last)}';
}

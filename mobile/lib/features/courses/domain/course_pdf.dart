import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/agenda/domain/agenda_pdf.dart';
import 'package:cafe_latte/features/courses/domain/course_library.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Print the chronological progression using the same offline fonts as the agenda export.
Future<Uint8List> coursePdf(String title, List<Entry> courses, List<Entry> notebook) async {
  final AgendaPdfAssets assets = await AgendaPdfAssets.load();
  final PdfColor accent = PdfColor.fromInt(LattePalette.light.crema.toARGB32());
  final pw.Document pdf = pw.Document(
    title: title,
    author: 'Café Latte',
    theme: pw.ThemeData.withFont(base: assets.regular, bold: assets.bold, fontFallback: [assets.fallback]),
  );
  List<pw.Widget> attachments(dynamic rows) => [
    for (final Json file in (rows as List? ?? []).cast<Json>())
      if (file['url'] case final String url)
        pw.UrlLink(
          destination: url,
          child: pw.Text(file['label'] as String, style: pw.TextStyle(color: accent)),
        )
      else
        pw.Text(file['label'] as String, style: pw.TextStyle(color: accent)),
  ];
  List<pw.Widget> lines(String text) => [for (final line in text.split('\n')) pw.Paragraph(text: line, margin: const pw.EdgeInsets.only(bottom: 3))];
  final Map<String, List<Entry>> sessions = courseSessions(notebook);
  int firstUse(Entry entry) => sessions[entry.id]?.first.start?.millisecondsSinceEpoch ?? 8640000000000000;
  final List<Entry> progression = [...courses]
    ..sort((a, b) {
      final int order = firstUse(a).compareTo(firstUse(b));
      return order == 0 ? a.title.compareTo(b.title) : order;
    });
  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      maxPages: 10000,
      footer: (c) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('$title    ·    ${c.pageNumber} / ${c.pagesCount}', style: const pw.TextStyle(fontSize: 9)),
      ),
      build: (context) => [
        pw.Align(
          alignment: pw.Alignment.centerLeft,
          child: pw.SvgImage(svg: assets.signature, width: 82, height: 23),
        ),
        pw.SizedBox(height: 16),
        pw.Text(translations.courses.progression, style: pw.TextStyle(color: accent)),
        pw.Text(title, style: pw.TextStyle(font: assets.display, fontSize: 30)),
        for (final course in progression) ...[
          pw.SizedBox(height: 14),
          pw.Text(
            [
              ?notebook.where((e) => e.id == course.data['chapterId']).firstOrNull?.title,
              for (final s in sessions[course.id] ?? <Entry>[]) [DateFormat.yMMMMd('fr').format(s.start!), s.data['group']].whereType<String>().join(' · '),
            ].join('   ·   '),
            style: pw.TextStyle(color: accent, fontSize: 10),
          ),
          pw.Text(course.title, style: pw.TextStyle(font: assets.display, fontSize: 20)),
          if (course.data['lessonTitle'] != null && course.data['lessonTitle'] != course.title) pw.Text(course.data['lessonTitle'] as String, style: pw.TextStyle(font: assets.bold)),
          ...lines(course.data['content'] as String? ?? ''),
          ...attachments(course.data['attachments']),
          for (final Json block in (course.data['additionalContents'] as List? ?? []).cast<Json>()) ...[
            pw.Text(block['title'] as String, style: pw.TextStyle(font: assets.bold)),
            ...lines((block['ops'] as List).map((op) => op['insert']).join().trimRight()),
            ...attachments(block['attachments']),
          ],
          for (final Json work in courseAssignments(course.data)) ...[
            ...lines('${translations.common.homework} · ${work['text']}'),
            ...attachments(work['attachments']),
          ],
        ],
      ],
    ),
  );
  return pdf.save();
}

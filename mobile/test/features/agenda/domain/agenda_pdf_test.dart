import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/agenda/domain/agenda_pdf.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdf/widgets.dart' as pw;

/// What the notebook's web export prints for shared cases, recorded by `carnet/tests/agenda-pdf.test.ts`.
final File _fixture = File('../packages/shared/fixtures/agenda-pdf.json');

/// List printed strings in reading order, leaving out empty cells, as the web recording does.
Iterable<String> _texts(Object? node) sync* {
  switch (node) {
    case pw.RichText(:final pw.InlineSpan text):
      final String printed = _spanText(text);
      if (printed.isNotEmpty) {
        yield printed;
      }
    case pw.MultiChildWidget(:final List<pw.Widget> children):
      yield* children.expand(_texts);
    case pw.Table(:final List<pw.TableRow> children):
      yield* children.expand((row) => row.children.expand(_texts));
    case pw.SingleChildWidget(:final pw.Widget? child):
      yield* _texts(child);
    case pw.Container(:final pw.Widget? child):
      yield* _texts(child);
    case final Iterable<pw.Widget> widgets:
      yield* widgets.expand(_texts);
  }
}

/// Join the text of [span] and its children.
String _spanText(pw.InlineSpan span) => switch (span) {
  pw.TextSpan(:final String? text, :final List<pw.InlineSpan>? children) => (text ?? '') + (children ?? []).map(_spanText).join(),
  _ => '',
};

/// Count the sheets of a rendered document.
int _pages(Uint8List bytes) => RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR'));
  final List<Json> cases = (jsonDecode(_fixture.readAsStringSync()) as List<dynamic>).cast<Json>();
  for (final Json sample in cases) {
    test('l’export PDF imprime comme le carnet web : ${sample['name']}', () async {
      final Json expected = sample['expected'] as Json;
      final agenda = AgendaPdf(
        day: DateTime.parse(sample['day'] as String),
        week: sample['range'] == 'week',
        filter: sample['filter'] as String,
        entries: [
          for (final Json item in (sample['items'] as List<dynamic>).cast<Json>())
            Entry(
              id: item['id'] as String,
              data: item['data'] as Json,
              revision: 1,
              dirty: false,
              deleted: false,
              generation: 0,
              conflict: null,
            ),
        ],
      );
      final int pages = _pages(await agenda.render());
      final AgendaPdfAssets assets = await AgendaPdfAssets.load();
      check(agenda.fileName).equals(expected['fileName'] as String);
      check(pages).equals(expected['pages'] as int);
      check([
        ..._texts(agenda.content(compact: false, assets: assets)),
        for (int page = 1; page <= pages; page++) ...agenda.footer(page: page, total: pages),
      ]).deepEquals((expected['texts'] as List<dynamic>).cast<String>());
    });
  }
}

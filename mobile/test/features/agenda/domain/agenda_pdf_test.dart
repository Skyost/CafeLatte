import 'dart:convert';
import 'dart:typed_data';

import 'package:cafe_latte/features/agenda/domain/agenda_pdf.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR'));
  test('le jour et la semaine génèrent des PDF, y compris pour un cahier de plusieurs pages', () async {
    final day = DateTime(2026, 11, 19);
    final entry = Entry(
      id: 'cours',
      data: {
        'kind': 'lesson',
        'title': 'Mathématiques – Fractions',
        'group': '6e 2',
        'location': 'Salle 203',
        'start': day.add(const Duration(hours: 11)).toIso8601String(),
        'end': day.add(const Duration(hours: 12)).toIso8601String(),
        'content': List.filled(
          110,
          'Comparer des parts égales et justifier le partage.',
        ).join('\n'),
        'homework': 'Terminer les exercices 8 et 9.',
      },
      revision: 1,
      dirty: false,
      deleted: false,
      generation: 0,
      conflict: null,
    );
    for (final week in [false, true]) {
      final Uint8List bytes = await agendaPdf(day, week, [entry], '6e 2');
      check(ascii.decode(bytes.take(5).toList())).equals('%PDF-');
      final int count = RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length;
      if (week) {
        check(count).equals(1);
      } else {
        check(count).isGreaterThan(1);
      }
    }
  });
  test('une semaine de 35 cours décalés tient sur une feuille A4', () async {
    final monday = DateTime(2026, 11, 16);
    final List<Entry> entries = List.generate(35, (i) {
      final int weekday = i ~/ 7;
      final DateTime start = monday.add(
        Duration(days: weekday, hours: 8 + i % 7, minutes: 5 + weekday * 3),
      );
      return Entry(
        id: 'cours-$i',
        data: {
          'kind': 'lesson',
          'title': 'Mathématiques',
          'group': '6e A',
          'location': 'Salle 203',
          'start': start.toIso8601String(),
          'end': start.add(const Duration(minutes: 50)).toIso8601String(),
          'content': 'Recherche en binôme, puis correction.',
          'homework': 'Reprendre le dernier exercice.',
        },
        revision: 1,
        dirty: false,
        deleted: false,
        generation: 0,
        conflict: null,
      );
    });
    for (final week in [false, true]) {
      final Uint8List bytes = await agendaPdf(monday, week, entries, null);
      check(RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes))).length.equals(1);
    }
  });
}

import 'package:cafe_latte/features/editor/domain/due_date.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  test('une échéance s’affiche de la même façon quel que soit l’éditeur qui l’a enregistrée', () {
    check(dueLabel('2026-12-03')).equals('jeudi 3 décembre');
    check(dueLabel('03/12/2026')).equals('jeudi 3 décembre');
    check(dueLabel('3/12/2026')).equals('jeudi 3 décembre');
    check(dueLabel(' lundi prochain ')).equals('lundi prochain');
    check(dueLabel('31/02/2026')).equals('31/02/2026');
  });

  test('le sélecteur de date relit les échéances du web, du téléphone et de PRONOTE', () {
    check(parseDueDate('2026-12-07')).equals(DateTime(2026, 12, 7));
    check(parseDueDate('07/12/2026')).equals(DateTime(2026, 12, 7));
    check(parseDueDate('pour lundi')).equals(null);
    check(parseDueDate(null)).equals(null);
  });
}

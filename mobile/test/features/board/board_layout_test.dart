import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/board/domain/board_layout.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:checks/checks.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('un écran sans mise en page reprend les réglages d’un nouvel écran', () {
    final BoardLayout layout = BoardLayout.fromJson(null);
    check(layout.background).equals('chalk');
    check(layout.backgroundFit).equals(BoxFit.cover);
    check(layout.cardOpacity).equals(100);
    check(layout.columns).equals(2);
    check(layout.free).isFalse;
  });

  test('la mise en page enregistrée garde les champs inconnus et les modules', () {
    final Json stored = {'background': 'bing', 'backgroundFit': 'contain', 'mode': 'free', 'columns': 3, 'future': true};
    final BoardLayout layout = BoardLayout.fromJson(stored).copyWith(cardOpacity: 70, snap: false);
    final List<BoardModule> modules = [
      BoardModule({'id': 'a', 'type': 'clock'}),
    ];
    check(layout.toJson(modules, stored)).deepEquals({
      'background': 'bing',
      'backgroundFit': 'contain',
      'mode': 'free',
      'columns': 3,
      'future': true,
      'cardOpacity': 70,
      'showModuleTitles': true,
      'snap': false,
      'widgets': modules,
    });
  });
}

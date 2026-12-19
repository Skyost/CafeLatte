import 'package:cafe_latte/design/widgets/footer_action.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

import '../support/local_app.dart';

/// Opens a page with a footer on a screen of [size], under a keyboard of 300 px.
Future<void> _open(WidgetTester tester, Size size) async {
  await pumpLocalApp(tester, LocalTestWorkspace());
  tester.view.physicalSize = size;
  tester.view.viewInsets = const FakeViewPadding(bottom: 300);
  addTearDown(tester.view.reset);
  tester
      .state<NavigatorState>(find.byType(Navigator).last)
      .push<void>(
        MaterialPageRoute(
          builder: (_) => SubPage(
            title: 'Page',
            footer: FooterAction.save(onPress: () {}),
            children: const [],
          ),
        ),
      );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(prepareLocalApp);

  testWidgets('l’action de bas de page reste au-dessus du clavier', (tester) async {
    await _open(tester, const Size(400, 800));
    check(tester.getRect(find.text('Enregistrer')).bottom).isLessThan(500);
  });

  testWidgets('l’action laisse la place aux champs quand le clavier occupe presque tout l’écran', (tester) async {
    await _open(tester, const Size(800, 500));
    check(tester.getRect(find.text('Enregistrer')).top).isGreaterThan(200);
  });
}

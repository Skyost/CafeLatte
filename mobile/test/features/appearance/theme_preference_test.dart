import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import '../../support/local_app.dart';

void main() {
  setUpAll(prepareLocalApp);

  Brightness shown(WidgetTester tester) => tester.element(find.byType(FScaffold).last).palette.brightness;

  testWidgets('le thème choisi dans Mon compte s’applique et reste enregistré sur l’appareil', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final workspace = LocalTestWorkspace();
    workspace.store.setTheme('dark');
    await pumpLocalApp(tester, workspace);
    check(shown(tester)).equals(Brightness.dark);

    await openAccountAt(tester, find.text('Apparence'));
    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();
    check(shown(tester)).equals(Brightness.light);
    check(workspace.store.theme).equals('system');

    // The automatic theme follows the phone.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    check(shown(tester)).equals(Brightness.dark);

    await tester.tap(find.text('Clair'));
    await tester.pumpAndSettle();
    check(shown(tester)).equals(Brightness.light);
    check(workspace.store.theme).equals('light');
  });
}

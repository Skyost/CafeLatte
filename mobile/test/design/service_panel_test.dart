import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/service_panel.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  testWidgets('le libellé de renouvellement reste lisible et utilisable en grand texte', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    bool renewed = false;
    const String renew = 'Renouveler la connexion';
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff000000),
        builder: (context, _) => FTheme(
          data: LattePalette.light.theme,
          child: Center(
            child: SizedBox(
              width: 288,
              child: ServicePanel(
                title: 'Connexion à PRONOTE',
                icon: FLucideIcons.link2,
                message: 'Reconnectez votre Espace Professeurs.',
                actions: [(label: renew, onPress: () => renewed = true)],
              ),
            ),
          ),
        ),
      ),
    );
    final Finder label = find.text(renew);
    final Finder button = find.byType(FButton);
    check(tester.getRect(button).contains(tester.getCenter(label))).isTrue;
    await tester.tap(label);
    await tester.pumpAndSettle();
    check(renewed).isTrue;
  });
}

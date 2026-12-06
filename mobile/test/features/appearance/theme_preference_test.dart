import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import '../../support/local_app.dart';

/// Luminance contrast between two opaque colors.
double _contrast(Color a, Color b) {
  final double first = a.computeLuminance();
  final double second = b.computeLuminance();
  return first >= second ? (first + .05) / (second + .05) : (second + .05) / (first + .05);
}

void main() {
  setUpAll(prepareLocalApp);

  for (final LattePalette palette in [LattePalette.light, LattePalette.dark]) {
    test('les boutons se détachent des fonds du carnet en thème ${palette.brightness.name}', () {
      final FButtonStyles buttons = palette.theme.buttonStyles;
      for (final FButtonSizeStyles sizes in [buttons.outline, buttons.secondary]) {
        for (final FButtonSizeVariant size in [FButtonSizeVariant.sm, FButtonSizeVariant.md]) {
          final FButtonStyle style = sizes.resolve({size});
          for (final Set<FTappableVariant> state in [
            <FTappableVariant>{},
            {FTappableVariant.pressed},
            {FTappableVariant.selected},
          ]) {
            final ShapeDecoration surface = style.decoration.resolve(state) as ShapeDecoration;
            final Color edge = (surface.shape as OutlinedBorder).side.color;
            check(surface.color!.a).equals(1);
            for (final Color background in [palette.page, palette.paper, palette.foam, palette.chrome]) {
              check(_contrast(edge, background)).isGreaterOrEqual(3);
            }
            check(_contrast(style.contentStyle.textStyle.resolve(state).color!, surface.color!)).isGreaterOrEqual(4.5);
          }
        }
      }
    });
  }

  Brightness shown(WidgetTester tester) => tester.element(find.byType(FScaffold).last).palette.brightness;

  testWidgets('les préférences de l’appareil sont accessibles avant l’ouverture d’un carnet', (tester) async {
    final LocalTestWorkspace workspace = LocalTestWorkspace()..session = null;
    await pumpLocalApp(tester, workspace);
    await tester.ensureVisible(find.text('Paramètres'));
    await tester.tap(find.text('Paramètres'));
    await tester.pumpAndSettle();
    expect(find.text('Mon compte'), findsNothing);
    expect(find.text('Sauvegarde du carnet'), findsNothing);
    await tester.tap(find.text('Sombre'));
    await tester.pumpAndSettle();
    check(workspace.store.theme).equals('dark');
    await tester.tap(find.text('Agenda et calendriers'));
    await tester.pumpAndSettle();
    expect(find.text('Calendrier scolaire'), findsOneWidget);
    expect(find.text('Calendrier du téléphone'), findsNothing);
    check(workspace.session).isNull;
  });

  testWidgets('le thème choisi dans les paramètres s’applique et reste enregistré sur l’appareil', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final workspace = LocalTestWorkspace();
    workspace.store.setTheme('dark');
    await pumpLocalApp(tester, workspace);
    check(shown(tester)).equals(Brightness.dark);

    await openSettings(tester);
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

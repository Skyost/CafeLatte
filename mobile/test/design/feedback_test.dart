import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  testWidgets('une alerte sur plusieurs lignes garde son icône près de la première ligne', (tester) async {
    const String message = 'Le serveur du carnet est momentanément injoignable. Réessayez dans un instant.';
    const String title = 'Connexion interrompue';
    for (final String? heading in [null, title]) {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          builder: (context, _) => FTheme(
            data: LattePalette.light.theme,
            child: Center(
              child: SizedBox(width: 235, child: NotebookAlert(message, title: heading)),
            ),
          ),
        ),
      );
      final Finder firstLine = find.text(heading ?? message);
      final Finder icon = find.byType(Icon);
      check(tester.getSize(find.text(message)).height).isGreaterThan(tester.getSize(icon).height * 2);
      check(tester.getTopLeft(icon).dx).isLessThan(tester.getTopLeft(firstLine).dx);
      check((tester.getTopLeft(icon).dy - tester.getTopLeft(firstLine).dy).abs()).isLessThan(4);
      check(tester.widget<Text>(firstLine).style?.fontFamily).equals(sans);
      check(tester.widget<Text>(find.text(message)).style?.fontFamily).equals(sans);
    }
  });
}

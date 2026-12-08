import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  Future<void> show(WidgetTester tester, double width) => tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xff000000),
      builder: (context, _) => FTheme(
        data: LattePalette.light.theme,
        child: Center(
          child: SizedBox(
            width: width,
            child: Segmented<String>(
              label: 'Type',
              icons: const {'lesson': FLucideIcons.notebookPen, 'meeting': FLucideIcons.users},
              wrapLabels: true,
              expand: true,
              values: const {'lesson': 'Cours', 'meeting': 'Réunion pédagogique'},
              value: 'lesson',
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('des choix avec icônes se partagent la largeur à parts égales', (tester) async {
    await show(tester, 360);
    final Finder choices = find.byWidgetPredicate((w) => w is FTappable);
    check(tester.getSize(choices.first).width).equals(tester.getSize(choices.last).width);
    check(tester.getTopLeft(choices.first).dy).equals(tester.getTopLeft(choices.last).dy);
  });

  testWidgets('des choix avec icônes s’empilent quand la place manque', (tester) async {
    await show(tester, 150);
    final Finder choices = find.byWidgetPredicate((w) => w is FTappable);
    check(tester.getTopLeft(choices.last).dy).isGreaterThan(tester.getTopLeft(choices.first).dy);
    check(tester.getSize(choices.first).width).equals(tester.getSize(choices.last).width);
    check(find.byType(Icon).evaluate()).length.equals(2);
  });
}

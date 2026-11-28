import 'dart:async';

import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/progress_dialog.dart';
import 'package:checks/checks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import '../support/finder_checks.dart';

void main() {
  Future<BuildContext> open(WidgetTester tester) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff000000),
        builder: (context, _) => FTheme(
          data: LattePalette.light.theme,
          child: Navigator(onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox.expand())),
        ),
      ),
    );
    return tester.element(find.byType(SizedBox).last);
  }

  testWidgets('une attente brève ne fait pas clignoter le dialogue', (tester) async {
    final BuildContext context = await open(tester);
    final Future<int> result = runWithProgress(context, label: 'Ouverture du cours…', task: () async => 7);
    await tester.pump();
    check(await result).equals(7);
    await tester.pump(const Duration(seconds: 1));
    check(find.text('Ouverture du cours…')).findsNothing();
  });

  testWidgets('une attente longue montre le dialogue puis le retire, même en cas d’erreur', (tester) async {
    final BuildContext context = await open(tester);
    final Completer<void> request = Completer();
    final Future<void> result = runWithProgress(context, label: 'Échange avec PRONOTE…', task: () => request.future);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 200));
    check(find.text('Échange avec PRONOTE…')).findsOne();
    request.completeError(const FormatException('Hors ligne'));
    await check(result).throws<FormatException>();
    await tester.pumpAndSettle();
    check(find.text('Échange avec PRONOTE…')).findsNothing();
  });
}

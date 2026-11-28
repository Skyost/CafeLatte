import 'package:cafe_latte/app.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/reminders/domain/reminder_scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import 'silent_reminders.dart';

/// A device-only notebook in memory, already open.
class LocalTestWorkspace extends Workspace {
  /// Creates the notebook, with [reminders] or silent ones.
  LocalTestWorkspace({ReminderScheduler? reminders}) : super(reminders: reminders ?? SilentReminderScheduler()) {
    store = AgendaStore(db: sqlite3.openInMemory());
    session = const Session.local();
    ready = true;
  }

  @override
  Future<void> initialize() async {}
}

/// Loads the French dates and the app's text typefaces, so that layouts are measured as on a phone.
Future<void> prepareLocalApp() async {
  await initializeDateFormatting('fr_FR');
  await (FontLoader('DM Sans')..addFont(rootBundle.load('assets/fonts/DMSans-Regular.ttf'))).load();
  await (FontLoader('DM Serif Text')..addFont(rootBundle.load('assets/fonts/DMSerifText-Regular.ttf'))).load();
}

/// Opens the app on [workspace] in a phone-sized window.
Future<void> pumpLocalApp(WidgetTester tester, Workspace workspace) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(workspace.store.db.close);
  await tester.pumpWidget(ProviderScope(overrides: [workspaceProvider.overrideWith((_) => workspace)], child: const LatteApp()));
  await tester.pumpAndSettle();
}

/// Opens the account page and brings [target] into view.
Future<void> openAccountAt(WidgetTester tester, Finder target) async {
  await tester.tap(find.bySemanticsLabel('Mon compte'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(target, 200, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

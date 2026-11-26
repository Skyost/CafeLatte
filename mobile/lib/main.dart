import 'package:cafe_latte/app.dart';
import 'package:cafe_latte/core/diagnostics/diagnostics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDiagnostics();
  await initializeDateFormatting('fr_FR');
  runApp(const ProviderScope(child: LatteApp()));
}

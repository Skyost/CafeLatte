import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/backup/presentation/backup_panel.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Consult the retention policy of the current instance; local notebooks never show a reset notice.
final FutureProviderFamily<DateTime?, String> _summerNotice = FutureProvider.autoDispose.family<DateTime?, String>((ref, origin) async {
  final Json info = await ref.read(workspaceProvider).api.call(origin, 'instance');
  final dynamic reset = info['annualReset'];
  if (reset is Json && reset['enabled'] == true && reset['noticeDate'] is String) {
    return DateTime.tryParse(reset['noticeDate'] as String);
  }
  return null;
});

/// Takes the teacher directly from the summer reminder to the offline-compatible backup.
class AnnualResetNotice extends ConsumerWidget {
  /// Creates the seasonal notice for this notebook.
  const AnnualResetNotice({super.key, required this.origin});

  /// Public origin of the account server.
  final String origin;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime? deadline = ref.watch(_summerNotice(origin)).asData?.value;
    if (deadline == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: LatteSpace.md),
      child: Column(
        spacing: LatteSpace.sm,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NotebookAlert(
            translations.courses.summerHint(date: DateFormat('d MMMM', 'fr_FR').format(deadline)),
            title: translations.courses.summer,
            icon: FLucideIcons.archive,
          ),
          FButton(
            variant: FButtonVariant.outline,
            onPress: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => SubPage(title: translations.backup.title, children: const [BackupPanel()]),
              ),
            ),
            child: Text(translations.backup.save),
          ),
        ],
      ),
    );
  }
}

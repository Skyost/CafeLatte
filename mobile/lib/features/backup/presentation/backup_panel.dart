import 'dart:typed_data';

import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/progress_dialog.dart';
import 'package:cafe_latte/features/backup/data/notebook_archive.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

/// Export and restore the same notebook archives as the web account page.
class BackupPanel extends ConsumerStatefulWidget {
  /// Creates the backup panel.
  const BackupPanel({super.key});

  @override
  ConsumerState<BackupPanel> createState() => _BackupPanelState();
}

class _BackupPanelState extends ConsumerState<BackupPanel> {
  /// Whether a backup is being saved or restored.
  bool busy = false;
  Future<void> transfer({required bool restore}) async {
    if (busy) {
      return;
    }
    final Workspace workspace = ref.read(workspaceProvider);
    final Session? session = workspace.session;
    if (session == null) {
      return;
    }
    setState(() => busy = true);
    try {
      if (restore) {
        final List<PlatformFile> picked = await FilePicker.pickFiles();
        if (picked.isEmpty || !mounted) {
          return;
        }
        final NotebookArchive archive = await runWithProgress(
          context,
          label: translations.backup.readingBackup,
          task: () async => NotebookArchive.read(await picked.first.xFile.readAsBytes()),
        );
        if (!mounted || workspace.session != session) {
          return;
        }
        final bool confirmed = await confirmAction(
          context,
          title: translations.backup.restoreTitle,
          text: translations.backup.restoreSummary(itemsCount: archive.items.length, filesCount: archive.files.length),
          confirm: translations.backup.restore,
          destructive: false,
        );
        if (!confirmed || !mounted) {
          return;
        }
        final int erased = archive.erasedCount(workspace.store, session.scope);
        final int count = workspace.restoreNotebook(archive, session);
        feedback(
          context,
          [
            translations.backup.restored(count: count, countCount: archive.items.length - count - erased),
            if (erased > 0) translations.backup.restoredErased(count: erased),
          ].join(' '),
        );
      } else {
        final Uint8List bytes = await runWithProgress(
          context,
          label: translations.backup.preparingBackup,
          task: workspace.exportNotebook,
        );
        if (!mounted || workspace.session != session) {
          return;
        }
        await FilePicker.saveFile(
          fileName: 'cafe-latte-${clock.now().toIso8601String().substring(0, 10)}.json',
          bytes: bytes,
          mimeType: 'application/json',
        );
      }
    } catch (error) {
      if (mounted) {
        feedback(context, message(error));
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => PaperPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          translations.backup.description,
        ),
        const SizedBox(height: LatteSpace.md),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FButton(
              variant: FButtonVariant.outline,
              mainAxisSize: MainAxisSize.min,
              prefix: const Icon(FLucideIcons.download),
              onPress: busy ? null : () => transfer(restore: false),
              child: Flexible(child: Text(translations.backup.save)),
            ),
            FButton(
              variant: FButtonVariant.outline,
              mainAxisSize: MainAxisSize.min,
              prefix: const Icon(FLucideIcons.upload),
              onPress: busy ? null : () => transfer(restore: true),
              child: Flexible(child: Text(translations.backup.chooseBackup)),
            ),
          ],
        ),
      ],
    ),
  );
}

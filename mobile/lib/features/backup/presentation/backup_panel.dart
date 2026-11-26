import 'dart:typed_data';

import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/headings.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/features/backup/data/notebook_archive.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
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
  String? progress;
  Future<void> transfer({required bool restore}) async {
    if (progress != null) {
      return;
    }
    final Workspace workspace = ref.read(workspaceProvider);
    final Session? session = workspace.session;
    if (session == null) {
      return;
    }
    setState(
      () => progress = restore ? translations.backup.readingBackup : translations.backup.preparingBackup,
    );
    try {
      if (restore) {
        final List<PlatformFile> picked = await FilePicker.pickFiles();
        if (picked.isEmpty) {
          return;
        }
        final archive = NotebookArchive.read(
          await picked.first.xFile.readAsBytes(),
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
        final int count = workspace.restoreNotebook(archive, session);
        feedback(
          context,
          translations.backup.restored(count: count, countCount: archive.items.length - count),
        );
      } else {
        final Uint8List bytes = await workspace.exportNotebook();
        if (!mounted || workspace.session != session) {
          return;
        }
        await FilePicker.saveFile(
          fileName: 'cafe-latte-${DateTime.now().toIso8601String().substring(0, 10)}.json',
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
        setState(() => progress = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) => PaperPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CardTitle(text: translations.backup.title, icon: FLucideIcons.archive),
        const SizedBox(height: 10),
        Text(
          translations.backup.description,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FButton(
              variant: FButtonVariant.outline,
              mainAxisSize: MainAxisSize.min,
              prefix: const Icon(FLucideIcons.download),
              onPress: progress == null ? () => transfer(restore: false) : null,
              child: Text(translations.backup.save),
            ),
            FButton(
              variant: FButtonVariant.outline,
              mainAxisSize: MainAxisSize.min,
              prefix: const Icon(FLucideIcons.upload),
              onPress: progress == null ? () => transfer(restore: true) : null,
              child: Text(translations.backup.chooseBackup),
            ),
          ],
        ),
        if (progress != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(progress!),
          ),
      ],
    ),
  );
}

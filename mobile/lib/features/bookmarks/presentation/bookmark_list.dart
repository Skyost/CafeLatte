import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/features/bookmarks/domain/bookmark_uri.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:simple_secure_storage/simple_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

/// The links the teacher opens in class.
class BookmarkList extends ConsumerStatefulWidget {
  /// Creates the link list.
  const BookmarkList({super.key});
  @override
  ConsumerState<BookmarkList> createState() => BookmarkListState();
}

/// State of the link list, which the home page asks to add a link.
class BookmarkListState extends ConsumerState<BookmarkList> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => migrate());
  }

  /// Turns the school portal saved by older versions into a link.
  Future<void> migrate() async {
    final Workspace w = ref.read(workspaceProvider);
    final Session? s = w.session;
    if (s == null) {
      return;
    }
    final key = 'portal-${s.scope}';
    try {
      final String? legacy = await SimpleSecureStorage.read(key);
      if (!mounted || w.session != s || legacy == null || bookmarkUri(legacy) == null) {
        return;
      }
      if (!w.entries.any((e) => e.kind == 'link' && e.data['url'] == legacy)) {
        w.save(const Uuid().v4(), {
          'kind': 'link',
          'title': translations.bookmarks.schoolPortal,
          'url': legacy,
        });
      }
      await SimpleSecureStorage.delete(key);
    } catch (_) {
      /* The original shortcut remains available for a later migration. */
    }
  }

  /// Opens the editor for [entry], or for a new link.
  Future<void> change([Entry? entry]) async {
    final Workspace w = ref.read(workspaceProvider);
    final Session? session = w.session;
    final Json? result = await showFDialog<Json>(
      context: context,
      builder: (context, style, animation) => _LinkEditor(entry: entry, animation: animation),
    );
    if (!mounted || result == null || w.session != session) {
      return;
    }
    try {
      w.save(entry?.id ?? const Uuid().v4(), result, before: entry);
    } catch (e) {
      feedback(context, message(e));
    }
  }

  /// Deletes a link, with a message that can bring it back.
  Future<void> remove(Entry e) async {
    final Workspace w = ref.read(workspaceProvider);
    final Session? session = w.session;
    try {
      w.save(e.id, e.data, before: e, deleted: true);
      undoableFeedback(context, translations.bookmarks.deleted(title: e.title), () {
        if (w.session != session) {
          return;
        }
        try {
          w.undoRemove(e.id);
        } catch (error) {
          if (mounted) {
            feedback(context, message(error));
          }
        }
      });
    } catch (error) {
      feedback(context, message(error));
    }
  }

  /// Opens a link in the browser.
  Future<void> open(Entry e) async {
    try {
      if (!await launchUrl(
        bookmarkUri(e.data['url'] as String)!,
        mode: LaunchMode.externalApplication,
      )) {
        throw StateError('navigation');
      }
    } catch (_) {
      if (mounted) {
        feedback(context, translations.bookmarks.openFailed);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Entry> list =
        ref
            .watch(workspaceProvider)
            .entries
            .where(
              (e) => !e.deleted && e.kind == 'link' && bookmarkUri(e.data['url'] as String? ?? '') != null,
            )
            .toList()
          ..sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          translations.bookmarks.description,
          style: const TextStyle(color: muted),
        ),
        const SizedBox(height: 14),
        if (list.isEmpty)
          PaperPanel(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(FLucideIcons.link2, color: roast, size: 26),
                const SizedBox(height: 12),
                Text(translations.bookmarks.empty, style: display.copyWith(fontSize: 22)),
                const SizedBox(height: 6),
                Text(
                  translations.bookmarks.emptyHint,
                  style: const TextStyle(color: muted),
                ),
              ],
            ),
          )
        else
          FTileGroup(
            children: [
              for (final e in list)
                FTile(
                  onPress: () => open(e),
                  prefix: const Icon(FLucideIcons.link2),
                  title: Text(e.title),
                  subtitle: Text(bookmarkUri(e.data['url'] as String)!.host),
                  suffix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconAction(
                        icon: FLucideIcons.pencil,
                        label: translations.bookmarks.edit(title: e.title),
                        onPress: () => change(e),
                      ),
                      IconAction(
                        icon: FLucideIcons.trash2,
                        label: translations.bookmarks.delete(title: e.title),
                        color: danger,
                        onPress: () => remove(e),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _LinkEditor extends StatefulWidget {
  const _LinkEditor({this.entry, required this.animation});
  final Entry? entry;
  final Animation<double> animation;
  @override
  State<_LinkEditor> createState() => _LinkEditorState();
}

class _LinkEditorState extends State<_LinkEditor> {
  late final title = TextEditingController(text: widget.entry?.title);
  late final url = TextEditingController(
    text: widget.entry?.data['url'] as String?,
  );
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    title.dispose();
    url.dispose();
    super.dispose();
  }

  void submit() {
    if (form.currentState!.validate()) {
      Navigator.pop(context, {
        'kind': 'link',
        'title': title.text.trim(),
        'url': bookmarkUri(url.text)!.toString(),
      });
    }
  }

  @override
  Widget build(BuildContext context) => FDialog(
    animation: widget.animation,
    builder: (context, style) => Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Text(
              widget.entry == null ? translations.common.addLink : translations.bookmarks.editLink,
              style: display.copyWith(fontSize: 24),
            ),
            FTextFormField(
              control: FTextFieldControl.managed(controller: title),
              label: Text(translations.bookmarks.name),
              textCapitalization: TextCapitalization.sentences,
              maxLength: 300,
              validator: (v) => (v ?? '').trim().isEmpty ? translations.bookmarks.nameRequired : null,
            ),
            FTextFormField(
              control: FTextFieldControl.managed(controller: url),
              label: Text(translations.bookmarks.address),
              hint: 'https://…',
              keyboardType: TextInputType.url,
              autocorrect: false,
              onSubmit: (_) => submit(),
              validator: (v) => bookmarkUri(v ?? '') == null ? translations.bookmarks.addressRequired : null,
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                FButton(
                  variant: FButtonVariant.outline,
                  mainAxisSize: MainAxisSize.min,
                  onPress: () => Navigator.pop(context),
                  child: Text(translations.common.cancel),
                ),
                FButton(
                  mainAxisSize: MainAxisSize.min,
                  onPress: submit,
                  child: Text(translations.common.save),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

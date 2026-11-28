import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/feedback.dart';
import 'package:cafe_latte/design/widgets/icon_action.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/sub_page.dart';
import 'package:cafe_latte/features/bookmarks/domain/bookmark_uri.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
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

  /// Opens the editor page for [entry], or for a new link, like the other entries of the notebook.
  Future<void> change([Entry? entry]) async {
    final Workspace w = ref.read(workspaceProvider);
    final Session? session = w.session;
    final Json? result = await Navigator.push<Json>(
      context,
      MaterialPageRoute(builder: (_) => _LinkEditor(entry: entry)),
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
        if (list.isEmpty)
          PaperPanel(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(FLucideIcons.link2, color: context.palette.roast, size: 26),
                const SizedBox(height: 12),
                Text(translations.bookmarks.empty, style: display.copyWith(fontSize: 22)),
                const SizedBox(height: 6),
                Text(
                  translations.bookmarks.emptyHint,
                  style: TextStyle(color: context.palette.muted),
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
                        color: context.palette.danger,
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

/// The page that names a link and its address.
class _LinkEditor extends StatefulWidget {
  const _LinkEditor({this.entry});

  /// Link to change, or null for a new one.
  final Entry? entry;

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

  /// Returns the link to the list once both fields are valid.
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
  Widget build(BuildContext context) => SubPage(
    title: widget.entry == null ? translations.common.addLink : translations.bookmarks.editLink,
    children: [
      Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            FTextFormField(
              control: FTextFieldControl.managed(controller: title),
              label: Text(translations.bookmarks.name),
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              maxLength: 300,
              autofocus: widget.entry == null,
              validator: (v) => (v ?? '').trim().isEmpty ? translations.bookmarks.nameRequired : null,
            ),
            FTextFormField(
              control: FTextFieldControl.managed(controller: url),
              label: Text(translations.bookmarks.address),
              hint: 'https://…',
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              onSubmit: (_) => submit(),
              validator: (v) => bookmarkUri(v ?? '') == null ? translations.bookmarks.addressRequired : null,
            ),
            const SizedBox(height: 4),
            FButton(
              onPress: submit,
              prefix: const Icon(FLucideIcons.check),
              child: Text(translations.common.save),
            ),
          ],
        ),
      ),
    ],
  );
}

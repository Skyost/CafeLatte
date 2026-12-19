part of 'entry_editor.dart';

/// Types offered when PRONOTE did not send its own list.
final List<String> _commonCategoryNames = [
  translations.common.lessons,
  translations.editor.practicalWork,
  translations.editor.tutorial,
  translations.editor.test,
];

/// The lesson's journal being edited, as PRONOTE keeps it: title, content types, contents, documents and homework.
class _LessonJournalDraft {
  /// Opens the journal of the entry [old].
  _LessonJournalDraft({required this.old})
    : readOnly = journalIsReadOnly(old['journalAccess']),
      categoryDrafts = Map<String, dynamic>.from(old['categoryDrafts'] as Map<dynamic, dynamic>? ?? {}),
      categoryBlocks = (old['lessonCategories'] as List<dynamic>? ?? []).whereType<Map<dynamic, dynamic>>().toList(),
      assignments = courseAssignments(old) {
    primary = _BlockDraft(
      row: {
        'id': old['contentId'],
        'plannedCategory': old['plannedCategory'],
        'title': old['lessonTitle'],
        'ops': old['contentOps'],
        'content': old['content'],
        'attachments': old['attachments'],
      },
      locked: readOnly,
      legacyKey: legacyKey(0, old['contentId'], old['plannedCategory'], old['lessonTitle']),
    );
    final List<dynamic> extra = old['additionalContents'] as List<dynamic>? ?? [];
    extraContents = [
      for (final (i, row) in extra.indexed) _BlockDraft(row: row as Json, locked: readOnly, legacyKey: legacyKey(i + 1, row['id'], row['plannedCategory'], row['title'])),
    ];
  }

  /// Older calendar imports can hold one combined body with several observed types.
  bool get combinedBody => old['nativeJournalRead'] != true && old['additionalContents'] == null && old['contentId'] == null && old['plannedCategory'] == null;

  /// Recovers a type key from a matching block in an older notebook.
  String? legacyKey(int index, Object? id, Object? planned, Object? title) {
    final Map<dynamic, dynamic>? stored = categoryBlocks.elementAtOrNull(index);
    if (stored == null || id != null || planned != null || old['nativeJournalRead'] == true) {
      return null;
    }
    return stored['title'] == (title ?? '') || (combinedBody && index == 0) ? stored['key'] as String? : null;
  }

  /// Entry as it was opened.
  final Json old;

  /// Whether PRONOTE refuses edits for this lesson.
  final bool readOnly;

  /// First editable block, promoted from the remaining contents when removed.
  late _BlockDraft primary;

  /// Types chosen offline, by content key, until PRONOTE confirms them.
  final Map<String, dynamic> categoryDrafts;

  /// Contents of the lesson with their PRONOTE type.
  final List<Map<dynamic, dynamic>> categoryBlocks;

  /// Title of the lesson.
  TextEditingController get title => primary.title;

  /// Rich text of the main content.
  q.QuillController get rich => primary.body;

  /// Documents of the main content.
  List<LessonFile> get attachments => primary.attachments;

  /// Contents after the first one.
  late final List<_BlockDraft> extraContents;

  /// Contents removed during this edit, disposed with the draft.
  final List<_BlockDraft> retiredBlocks = [];

  /// Homework, each with its due date and documents.
  final List<Assignment> assignments;

  /// Types offered for the contents.
  List<String> get categoryNames {
    final List<String> options = (old['categoryOptions'] as List<dynamic>? ?? []).whereType<String>().toList();
    return options.isEmpty ? _commonCategoryNames : options;
  }

  /// Type keys attached to the visible block, including older combined calendar entries.
  List<String?> keysFor(_BlockDraft block, int index) {
    final String? key = block.categoryKey;
    if (combinedBody && index == 0 && categoryBlocks.length > 1 && key == categoryBlocks.first['key']) {
      return categoryBlocks.map((row) => row['key'] as String).toList();
    }
    return [key];
  }

  /// Last observed type for a provider key.
  String observedType(String? key) => categoryBlocks.where((row) => row['key'] == key).firstOrNull?['name'] as String? ?? '';

  /// Type actually shown to the teacher, including a pending local choice.
  String selectedType(_BlockDraft block, int index, String? key) {
    final String observed = observedType(key);
    final String? legacy = index == 0 && categoryBlocks.length <= 1 ? categoryDrafts['single'] as String? : null;
    return readOnly ? observed : categoryDrafts[key] as String? ?? block.plannedCategory ?? legacy ?? observed;
  }

  /// Successful reads are shared across this draft's content and homework pickers.
  DocumentLibrary? _catalogue;
  Session? _catalogueSession;

  /// Provides a catalogue only for a lesson connected to the active teacher account.
  LibraryAccess? libraryFor(Workspace workspace, String? itemId) {
    final Session? session = workspace.session;
    if (itemId == null || session == null || session.local || old['schoolId'] == null) {
      return null;
    }
    return ([LibraryEdit? edit]) async {
      if (workspace.session != session) {
        throw FormatException(translations.common.notebookChanged);
      }
      if (edit == null && _catalogueSession == session && _catalogue != null && workspace.session == session) {
        return _catalogue!;
      }
      final List<LessonFile> attached = _catalogue?.attached ?? [];
      _catalogue = null;
      final DocumentLibrary result = await readDocumentLibrary(workspace, itemId, edit);
      if (result.confirmation != null) {
        _catalogue = DocumentLibrary({...result}..remove('confirmation'));
        return result;
      }
      if (edit != null) {
        for (final List<LessonFile> files in [attachments, ...extraContents.map((b) => b.attachments), ...assignments.map((a) => a.attachments)]) {
          edit.updateDraft(files, attached);
        }
      }
      _catalogue = result;
      _catalogueSession = session;
      return result;
    };
  }

  /// Exports the type of each block and portable resource references.
  Future<EventContent> snapshot(String fallbackTitle, Workspace workspace, String? itemId) async {
    final List<Json> blocks = [];
    bool mixedTypes = false;
    for (final (index, block) in [primary, ...extraContents].indexed) {
      final Set<String> types = keysFor(block, index).map((key) => selectedType(block, index, key)).toSet();
      final Json row = block.toJson()..remove('plannedCategory');
      if (types.length == 1 && types.first.isNotEmpty) {
        row['plannedCategory'] = types.first;
      } else if (types.length > 1) {
        mixedTypes = true;
      }
      blocks.add(row);
    }
    final String source = title.text.trim().isEmpty ? fallbackTitle : title.text.trim();
    final String? schoolId = old['schoolId'] as String?;
    final List<Json> work = (jsonDecode(jsonEncode(assignments)) as List).cast<Json>();
    EventContent snapshotWith(List<Json> attached) => EventContent.snapshot(source: source, blocks: blocks, assignments: work, schoolId: schoolId, attached: attached, mixedTypes: mixedTypes);
    final EventContent snapshot = snapshotWith([]);
    final LibraryAccess? load = libraryFor(workspace, itemId);
    if (snapshot.omitted && load != null) {
      try {
        final DocumentLibrary library = await load();
        return snapshotWith(library.attached);
      } on Exception {
        // Offline drafts can still copy their transferable text, local files and links.
        return snapshot;
      }
    }
    return snapshot;
  }

  /// Pastes into the draft, retaining the target's own identifiers when updating its typed blocks.
  void paste(EventContent copied, {required bool replace}) {
    final bool sameSchool = old['schoolId'] == copied.schoolId;
    Json portable(Json file) {
      final Json copy = Map.of(file);
      if (!sameSchool) {
        copy.remove('libraryId');
      }
      return copy;
    }

    final List<Json> blocks = [
      for (final row in copied.blocks) {...row, 'attachments': (row['attachments'] as List<Json>).map(portable).toList()},
    ];
    final String firstType = selectedType(primary, 0, primary.categoryKey);
    final bool empty = extraContents.isEmpty && title.text.trim().isEmpty && rich.document.toPlainText().trim().isEmpty && attachments.isEmpty && (firstType.isEmpty || firstType == 'Aucune');
    if (replace || (blocks.isNotEmpty && empty)) {
      final List<_BlockDraft> previous = [primary, ...extraContents];
      retiredBlocks.addAll(previous);
      categoryDrafts.clear();
      for (final (i, row) in blocks.indexed) {
        final _BlockDraft? prior = previous.elementAtOrNull(i);
        final String? key = prior?.categoryKey;
        if (prior?.id == null || key == null) {
          continue;
        }
        final String original = observedType(key);
        final String? type = row['plannedCategory'] as String?;
        if ((type == null || type == 'Aucune') && original.isNotEmpty && original != 'Aucune') {
          continue;
        }
        row['id'] = prior!.id;
        row.remove('plannedCategory');
        if (type != null && type != original) {
          categoryDrafts[key] = type;
        }
      }
      primary = _BlockDraft(row: blocks.isEmpty ? {} : blocks.removeAt(0), locked: false);
      extraContents.clear();
    }
    extraContents.addAll(blocks.map((row) => _BlockDraft(row: row, locked: false)));
    if (replace) {
      assignments.clear();
    }
    for (final Json row in copied.assignments) {
      assignments.add(
        Assignment({
          ...row,
          'attachments': (row['attachments'] as List<Json>).map(portable).toList(),
        }),
      );
    }
  }

  /// Checks the documents, then writes the journal into the entry being saved.
  void write(Json data, {bool validate = true}) {
    if (validate) {
      for (final Json a in [
        ...attachments,
        for (final b in extraContents) ...b.attachments,
        for (final task in assignments) ...task.attachments,
      ]) {
        if ((a['label'] as String).trim().isEmpty) {
          throw FormatException(translations.editor.documentNameRequired);
        }
        if (a['url'] != null) {
          final Uri? u = Uri.tryParse(a['url'] as String);
          if (u == null || !{'http', 'https'}.contains(u.scheme) || u.host.isEmpty || u.userInfo.isNotEmpty) {
            throw FormatException(translations.common.invalidUrl);
          }
        }
      }
    }
    data['contentOps'] = rich.document.toDelta().toJson();
    data['content'] = rich.document.toPlainText().replaceFirst(
      RegExp(r'\n$'),
      '',
    );
    data['categoryDrafts'] = categoryDrafts;
    data['lessonTitle'] = title.text.trim();
    if (primary.plannedCategory != null) {
      data['plannedCategory'] = primary.plannedCategory;
    } else {
      data.remove('plannedCategory');
    }
    if (primary.id != null) {
      data['contentId'] = primary.id;
    } else {
      data.remove('contentId');
    }
    data['attachments'] = attachments;
    if (old.containsKey('additionalContents') || extraContents.isNotEmpty || retiredBlocks.isNotEmpty) {
      data['additionalContents'] = [
        for (final b in extraContents) b.toJson(),
      ];
    }
    data['assignments'] = assignments.where((r) => r['text'].toString().trim().isNotEmpty || (r['attachments'] as List).isNotEmpty).toList();
    data['homework'] = (data['assignments'] as List<dynamic>).map((r) => r['text']).join('\n\n');
  }

  /// Releases the editors.
  void dispose() {
    primary.dispose();
    for (final _BlockDraft b in [...extraContents, ...retiredBlocks]) {
      b.dispose();
    }
  }
}

/// A text field of the entry editor, on one line or several.
class _EditorField extends StatelessWidget {
  /// Creates a field editing [controller].
  const _EditorField({
    required this.controller,
    required this.label,
    this.readOnly = false,
    this.hint,
  });

  /// Text being edited.
  final TextEditingController controller;

  /// Field label.
  final String label;

  /// Whether the text can only be read.
  final bool readOnly;

  /// Example shown while the field is empty.
  final String? hint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: LatteSpace.lg),
    child: FTextField(
      control: FTextFieldControl.managed(controller: controller),
      readOnly: readOnly,
      label: Text(label),
      hint: hint,
      textCapitalization: TextCapitalization.sentences,
    ),
  );
}

/// The journal section of the lesson editor.
class _LessonJournalSection extends ConsumerStatefulWidget {
  /// Creates the section editing [draft].
  const _LessonJournalSection({
    required this.draft,
    required this.heading,
    required this.start,
    required this.itemId,
    required this.onBusy,
  });

  /// Journal being edited.
  final _LessonJournalDraft draft;

  /// Journal heading with its copy and paste actions.
  final Widget heading;

  /// Start used for homework deadlines; reusable plans have no calendar occurrence.
  final DateTime? start;

  /// Entry the documents belong to.
  final String? itemId;

  /// Called when a file transfer starts or ends.
  final ValueChanged<bool> onBusy;

  @override
  ConsumerState<_LessonJournalSection> createState() => _LessonJournalSectionState();
}

class _LessonJournalSectionState extends ConsumerState<_LessonJournalSection> {
  /// Homework just added, whose instructions are ready to be typed.
  Assignment? added;

  /// Keep edits on the same block when a preceding content is removed.
  void removeContent(_BlockDraft block) => setState(() {
    final _LessonJournalDraft draft = widget.draft;
    if (draft.extraContents.isEmpty) {
      return;
    }
    draft.categoryDrafts.remove(block.categoryKey);
    if (identical(draft.primary, block)) {
      draft.categoryDrafts.remove('single');
      draft.primary = draft.extraContents.removeAt(0);
    } else {
      draft.extraContents.remove(block);
    }
    draft.retiredBlocks.add(block);
  });

  @override
  Widget build(BuildContext context) {
    final _LessonJournalDraft draft = widget.draft;
    final bool readOnly = draft.readOnly;
    final Workspace workspace = ref.read(workspaceProvider);
    final List<_BlockDraft> contents = [draft.primary, ...draft.extraContents];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.heading,
        if (readOnly) ...[
          NotebookAlert(translations.editor.journalUnavailableHint, title: translations.editor.journalUnavailable, icon: FLucideIcons.lock),
          const SizedBox(height: LatteSpace.lg),
        ],
        if (!readOnly && draft.categoryBlocks.length > 1 && draft.categoryDrafts['single'] != null)
          Padding(
            padding: const EdgeInsets.only(bottom: LatteSpace.md),
            child: Text(
              translations.editor.plannedCategory(single: draft.categoryDrafts['single'] as Object),
              style: TextStyle(color: context.palette.muted),
            ),
          ),
        for (final (index, block) in contents.indexed)
          _JournalContent(
            key: ObjectKey(block),
            standalone: widget.start == null,
            draft: draft,
            block: block,
            index: index,
            itemId: widget.itemId,
            workspace: workspace,
            onBusy: widget.onBusy,
            onRemove: () => removeContent(block),
            onCategory: (key, value) => setState(() {
              if ((index == 0 && draft.categoryBlocks.length <= 1) || draft.categoryDrafts['single'] == value) {
                draft.categoryDrafts.remove('single');
              }
              if (key == null) {
                block.plannedCategory = value?.isEmpty == false ? value : null;
              } else if (value == null || value.isEmpty || draft.categoryBlocks.any((b) => b['key'] == key && b['name'] == value)) {
                draft.categoryDrafts.remove(key);
              } else {
                draft.categoryDrafts[key] = value;
              }
            }),
          ),
        if (!readOnly)
          Padding(
            padding: const EdgeInsets.only(top: LatteSpace.lg),
            child: FButton(
              variant: FButtonVariant.outline,
              prefix: const Icon(FLucideIcons.plus),
              onPress: () => setState(() => draft.extraContents.add(_BlockDraft(row: {}, locked: false))),
              child: Flexible(child: Text(translations.editor.addContent, textAlign: TextAlign.center)),
            ),
          ),
        SectionLabel(text: translations.common.homework),
        for (final (index, task) in draft.assignments.indexed)
          _AssignmentEditor(
            key: ObjectKey(task),
            number: index + 1,
            task: task,
            focused: task == added,
            loadLibrary: draft.libraryFor(workspace, widget.itemId),
            readOnly: readOnly,
            start: widget.start,
            itemId: widget.itemId,
            workspace: workspace,
            onBusy: widget.onBusy,
            onRemove: () => setState(() => draft.assignments.remove(task)),
          ),
        if (draft.assignments.isEmpty && readOnly) Text(translations.editor.noAssignment, style: TextStyle(color: context.palette.muted)),
        if (!readOnly)
          FButton(
            variant: FButtonVariant.outline,
            prefix: const Icon(FLucideIcons.plus),
            onPress: () => setState(
              () => draft.assignments.add(added = Assignment.empty()),
            ),
            child: Flexible(child: Text(translations.editor.addAssignment, textAlign: TextAlign.center)),
          ),
      ],
    );
  }
}

/// A journal block with its own title, category, rich text and documents.
class _JournalContent extends StatelessWidget {
  /// Edits [block] at [index] in the journal.
  const _JournalContent({
    super.key,
    required this.draft,
    required this.standalone,
    required this.block,
    required this.index,
    required this.itemId,
    required this.workspace,
    required this.onBusy,
    required this.onRemove,
    required this.onCategory,
  });

  /// Entry being edited.
  final _LessonJournalDraft draft;

  /// An independent library sheet has a name separate from the journal title.
  final bool standalone;

  /// Content represented by this section.
  final _BlockDraft block;

  /// Position in the displayed sequence.
  final int index;

  /// Notebook item owning the documents.
  final String? itemId;

  /// Workspace providing the file operations.
  final Workspace workspace;

  /// Notifies the editor of document transfers.
  final ValueChanged<bool> onBusy;

  /// Removes this block from the draft.
  final VoidCallback onRemove;

  /// Stores the selected type for an existing or new block.
  final void Function(String?, String?) onCategory;

  /// Identifies a type from a combined calendar entry by its original position and title.
  String combinedLabel(int position) {
    final String title = draft.categoryBlocks[position]['title'] as String? ?? '';
    return title.isEmpty ? translations.editor.contentTypeNumber(index: position + 1) : translations.editor.contentTypeTitled(index: position + 1, title: title);
  }

  @override
  Widget build(BuildContext context) {
    final bool multiple = draft.extraContents.isNotEmpty;
    final List<String?> keys = draft.keysFor(block, index);
    final bool combined = keys.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (index > 0) const SizedBox(height: LatteSpace.lg),
        _EditorField(
          controller: block.title,
          label: multiple
              ? translations.editor.contentTitleNumber(index: index + 1)
              : standalone
              ? translations.courses.contentTitle
              : translations.editor.lessonTitle,
          readOnly: draft.readOnly,
        ),
        for (final (j, categoryKey) in keys.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: LatteSpace.lg),
            child: _ContentType(
              draft: draft,
              block: block,
              categoryKey: categoryKey,
              index: index,
              label: combined
                  ? combinedLabel(j)
                  : multiple
                  ? translations.editor.contentTypeNumber(index: index + 1)
                  : translations.editor.contentType,
              onChanged: (value) => onCategory(categoryKey, value),
            ),
          ),
        FLabel(
          layout: FLabelLayout.vertical,
          label: Text(multiple ? translations.editor.contentTextNumber(index: index + 1) : translations.common.lessonContent),
          child: LessonBodyEditor(controller: block.body),
        ),
        const SizedBox(height: LatteSpace.lg),
        LessonFiles(rows: block.attachments, loadLibrary: draft.libraryFor(workspace, itemId), workspace: workspace, itemId: itemId, readOnly: draft.readOnly, onBusy: onBusy),
        if (multiple && !draft.readOnly)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FButton(
              variant: FButtonVariant.ghost,
              mainAxisSize: MainAxisSize.min,
              onPress: onRemove,
              prefix: Icon(FLucideIcons.trash2, color: context.palette.danger),
              child: Text(translations.editor.removeContent, style: TextStyle(color: context.palette.danger)),
            ),
          ),
      ],
    );
  }
}

/// Type of one block, including types observed before the full journal was imported.
class _ContentType extends StatelessWidget {
  /// Selects the type using the school's available choices.
  const _ContentType({
    required this.draft,
    required this.block,
    required this.categoryKey,
    required this.index,
    required this.label,
    required this.onChanged,
  });

  /// Journal containing the observed types.
  final _LessonJournalDraft draft;

  /// Block receiving a type.
  final _BlockDraft block;

  /// Stable key if PRONOTE has already identified the block.
  final String? categoryKey;

  /// Position of the block in the editor.
  final int index;

  /// Field name shown above the selection.
  final String label;

  /// Stores the teacher's choice.
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final List<Map<dynamic, dynamic>> matches = draft.categoryBlocks.where((b) => b['key'] == categoryKey).toList();
    final String original = matches.firstOrNull?['name'] as String? ?? '';
    final String selected = draft.selectedType(block, index, categoryKey);
    final Set<String> names = {
      if (original.isEmpty) '',
      ...draft.categoryNames,
      ...draft.categoryBlocks.map((b) => b['name']).whereType<String>().where((n) => n != 'Aucune'),
      if (original.isNotEmpty) original,
      if (selected.isNotEmpty) selected,
    };
    return FSelect<String>(
      key: ValueKey((categoryKey, selected)),
      label: Text(label),
      enabled: !draft.readOnly && matches.length <= 1,
      items: {for (final String name in names) name.isEmpty ? (draft.readOnly ? translations.common.notProvided : translations.editor.chooseType) : name: name},
      control: FSelectControl.managed(initial: selected, onChange: onChanged),
    );
  }
}

/// One homework, with its instructions, due date and documents.
class _AssignmentEditor extends StatefulWidget {
  /// Creates the editor of [task].
  const _AssignmentEditor({
    super.key,
    required this.number,
    required this.task,
    this.focused = false,
    required this.loadLibrary,
    required this.readOnly,
    required this.start,
    required this.itemId,
    required this.workspace,
    required this.onBusy,
    required this.onRemove,
  });

  /// Reads the catalogue shared by the open lesson.
  final LibraryAccess? loadLibrary;

  /// Position among the homework of the lesson, from 1.
  final int number;

  /// Whether the instructions take the focus when the homework appears.
  final bool focused;

  /// Homework, edited in place.
  final Assignment task;

  /// Whether PRONOTE refuses edits for this lesson.
  final bool readOnly;

  /// Agenda date of the lesson; reusable plans have none, and their homework no deadline.
  final DateTime? start;

  /// Entry the documents belong to.
  final String? itemId;

  /// Notebook used to read and send files.
  final Workspace workspace;

  /// Called when a file transfer starts or ends.
  final ValueChanged<bool> onBusy;

  /// Removes the homework from the lesson.
  final VoidCallback onRemove;

  @override
  State<_AssignmentEditor> createState() => _AssignmentEditorState();
}

class _AssignmentEditorState extends State<_AssignmentEditor> {
  final FocusNode instructions = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.focused) {
      // Another field may still hold the focus, which a plain autofocus would respect.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          instructions.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    instructions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Assignment task = widget.task;
    final bool readOnly = widget.readOnly;
    final DateTime? due = parseDueDate(task.due);
    return Padding(
      padding: const EdgeInsets.only(bottom: LatteSpace.md),
      // The card keeps the instructions, the date and the documents of one homework together.
      child: PaperPanel(
        // The height of the removal button already spaces the heading.
        padding: EdgeInsets.fromLTRB(LatteSpace.lg, readOnly ? LatteSpace.lg : LatteSpace.xs, LatteSpace.lg, LatteSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: LatteSpace.md,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    translations.editor.assignmentNumber(number: widget.number),
                    style: const TextStyle(fontWeight: LatteWeight.semibold),
                  ),
                ),
                if (!readOnly) IconAction(icon: FLucideIcons.x, label: translations.editor.removeAssignment, onPress: widget.onRemove),
              ],
            ),
            FTextField.multiline(
              control: FTextFieldControl.managed(
                initial: TextEditingValue(text: task.text),
                onChange: (v) => task.text = v.text,
              ),
              focusNode: instructions,
              readOnly: readOnly,
              minLines: 2,
              label: Text(translations.editor.assignmentText),
              description: !readOnly || task.due == null ? null : Text(translations.editor.dueOn(due: dueLabel(task.due!))),
            ),
            if (!readOnly && widget.start != null)
              DayField(
                label: translations.editor.due,
                value: due,
                hint: translations.editor.chooseDue,
                // A calendar feed can supply a deadline written in plain words.
                description: due == null && task.due != null ? task.due : null,
                onChanged: (day) => setState(() => task.due = DateFormat('dd/MM/yyyy').format(day)),
                onCleared: () => setState(() => task.due = null),
              ),
            if (!readOnly || task.attachments.isNotEmpty)
              LessonFiles(
                heading: translations.editor.homeworkDocuments,
                rows: task.attachments,
                loadLibrary: widget.loadLibrary,
                workspace: widget.workspace,
                itemId: widget.itemId,
                readOnly: readOnly,
                onBusy: widget.onBusy,
              ),
          ],
        ),
      ),
    );
  }
}

/// Content and homework of the previous lesson with the same class.
class PreviousLesson extends ConsumerWidget {
  /// Creates the summary of the lesson before [start].
  const PreviousLesson({
    super.key,
    this.schoolId,
    required this.group,
    required this.start,
    required this.id,
  });

  /// School of the lesson.
  final String? schoolId;

  /// Class of the lesson.
  final String group;

  /// Start of the lesson being edited.
  final DateTime start;

  /// Lesson being edited, excluded from the search.
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String name = group.trim().toLowerCase();
    if (name.isEmpty) {
      return const SizedBox.shrink();
    }
    Entry? previous;
    for (final Entry entry in ref.watch(workspaceProvider).entries) {
      final DateTime? date = entry.start;
      if (entry.deleted ||
          entry.hidden ||
          entry.id == id ||
          entry.kind != 'lesson' ||
          entry.data['schoolId'] != schoolId ||
          entry.data['sourceStatus'] == 'cancelled' ||
          date == null ||
          !date.isBefore(start) ||
          (entry.data['group'] as String? ?? '').trim().toLowerCase() != name) {
        continue;
      }
      if (previous == null || date.isAfter(previous.start!)) {
        previous = entry;
      }
    }
    if (previous == null) {
      return const SizedBox.shrink();
    }
    final List<Assignment> work = courseAssignments(previous.data);
    return _EditorSection(
      title: translations.editor.previousLesson(start: DateFormat('d MMM', 'fr_FR').format(previous.start!)),
      initiallyOpen: false,
      children: [
        Column(
          crossAxisAlignment: .start,
          spacing: LatteSpace.xs,
          children: [
            Text(
              previous.lessonHeading,
              style: const TextStyle(fontWeight: LatteWeight.semibold),
            ),
            if (lessonBody(previous.data).isNotEmpty) Text(lessonBody(previous.data)),
            if (work.isNotEmpty)
              Text(
                translations.common.homework,
                style: TextStyle(
                  color: context.palette.espresso,
                  fontWeight: LatteWeight.semibold,
                ),
              ),
            for (final task in work)
              Text(
                '• ${task.text}${task.due == null ? '' : ' · ${dueLabel(task.due!)}'}',
              ),
            if (lessonBody(previous.data).isEmpty && work.isEmpty)
              Text(
                translations.editor.noLessonContent,
                style: TextStyle(color: context.palette.muted),
              ),
          ],
        ),
      ],
    );
  }
}

/// Editable state belonging to one content throughout additions and removals.
class _BlockDraft {
  /// Opens a saved content, or an empty row for a new one.
  _BlockDraft({required Json row, required bool locked, this.legacyKey})
    : id = row['id'] as String?,
      plannedCategory = row['plannedCategory'] as String?,
      title = TextEditingController(text: (row['title'] ?? '') as String?),
      body = lessonController({
        'contentOps': row['ops'],
        'content': row['content'] ?? (row['ops'] as List? ?? []).map((o) => o['insert']).join().replaceFirst(RegExp(r'\n$'), ''),
      })..readOnly = locked,
      attachments = [
        for (final a in row['attachments'] as List? ?? []) LessonFile(Map<String, dynamic>.from(a as Map<dynamic, dynamic>)),
      ];

  /// Key retained by older backups without the provider ID.
  final String? legacyKey;

  /// Requested type until PRONOTE creates the block.
  String? plannedCategory;

  /// Same FNV-1a key as the notebook server uses for an identified content block.
  String? get categoryKey {
    if (id == null) {
      return legacyKey;
    }
    int hash = 2166136261;
    for (final int rune in id!.runes) {
      final int firstUnit = rune <= 0xffff ? rune : 0xd800 + ((rune - 0x10000) >> 10);
      hash = ((hash ^ firstUnit) * 16777619) & 0xffffffff;
    }
    return hash.toRadixString(16);
  }

  /// Native identifier for synchronization.
  final String? id;

  /// Editable title.
  final TextEditingController title;

  /// Formatted lesson text.
  final q.QuillController body;

  /// Documents attached to this content.
  final List<LessonFile> attachments;

  /// Serializes an additional content for the notebook.
  Json toJson() => {
    if (id != null) 'id': id,
    if (plannedCategory != null) 'plannedCategory': plannedCategory,
    'title': title.text.trim(),
    'ops': body.document.toDelta().toJson(),
    'attachments': attachments,
  };

  /// Releases the text controllers.
  void dispose() {
    title.dispose();
    body.dispose();
  }
}

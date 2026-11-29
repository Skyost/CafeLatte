part of 'entry_editor.dart';

/// Types offered when PRONOTE did not send its own list.
final List<String> _commonCategoryNames = [
  translations.common.lessons,
  translations.editor.practicalWork,
  translations.editor.tutorial,
  translations.editor.test,
];

/// Reads a PRONOTE due date written as dd/MM/yyyy, or an ISO date.
DateTime? _dueDate(String? raw) {
  if (raw == null) {
    return null;
  }
  final List<String> parts = raw.split('/');
  return DateTime.tryParse(
    parts.length == 3 ? parts.reversed.join('-') : raw,
  );
}

/// The lesson's journal being edited, as PRONOTE keeps it: title, content types, contents, documents and homework.
class _LessonJournalDraft {
  /// Opens the journal of the entry [old].
  _LessonJournalDraft({required this.old})
    : readOnly = journalIsReadOnly(old['journalAccess']),
      primaryId = old['contentId'] as String?,
      categoryDrafts = Map<String, dynamic>.from(old['categoryDrafts'] as Map<dynamic, dynamic>? ?? {}),
      categoryBlocks = (old['lessonCategories'] as List<dynamic>? ?? []).whereType<Map<dynamic, dynamic>>().toList(),
      title = TextEditingController(text: old['lessonTitle'] as String? ?? ''),
      attachments = [
        for (final a in old['attachments'] as List<dynamic>? ?? []) Map<String, dynamic>.from(a as Map<dynamic, dynamic>),
      ],
      assignments = courseAssignments(old)
          .map(
            (a) => <String, dynamic>{
              ...a,
              'attachments': [
                for (final f in a['attachments'] as List<dynamic>? ?? []) Map<String, dynamic>.from(f as Map<dynamic, dynamic>),
              ],
            },
          )
          .toList() {
    rich = lessonController(old)..readOnly = readOnly;
    extraContents = [
      for (final row in old['additionalContents'] as List<dynamic>? ?? []) _BlockDraft(row: row as Json, locked: readOnly),
    ];
  }

  /// Entry as it was opened.
  final Json old;

  /// Whether PRONOTE refuses edits for this lesson.
  final bool readOnly;

  /// PRONOTE identifier of the main content, or null once it is removed.
  String? primaryId;

  /// Types chosen offline, by content key, until PRONOTE confirms them.
  final Map<String, dynamic> categoryDrafts;

  /// Contents of the lesson with their PRONOTE type.
  final List<Map<dynamic, dynamic>> categoryBlocks;

  /// Title of the lesson.
  final TextEditingController title;

  /// Rich text of the main content.
  late final q.QuillController rich;

  /// Documents of the main content.
  final List<Json> attachments;

  /// Contents after the first one.
  late final List<_BlockDraft> extraContents;

  /// Contents removed during this edit, disposed with the draft.
  final List<_BlockDraft> retiredBlocks = [];

  /// Homework, each with its due date and documents.
  final List<Json> assignments;

  /// Types offered for the contents.
  List<String> get categoryNames {
    final List<String> options = (old['categoryOptions'] as List<dynamic>? ?? []).whereType<String>().toList();
    return options.isEmpty ? _commonCategoryNames : options;
  }

  /// Appends independent copies of the blocks and homework, preserving destination identifiers.
  void append(EventContent copied) {
    final List<Json> blocks = copied.blocks.toList();
    if (blocks.isNotEmpty && extraContents.isEmpty && title.text.trim().isEmpty && rich.document.toPlainText().trim().isEmpty && attachments.isEmpty) {
      final Json first = blocks.removeAt(0);
      title.text = first['title'] as String;
      rich.document = q.Document.fromJson(first['ops'] as List<dynamic>);
      attachments.addAll((first['attachments'] as List<Json>).map(Map<String, dynamic>.of));
    }
    extraContents.addAll(blocks.map((row) => _BlockDraft(row: row, locked: false)));
    for (final Json row in copied.assignments) {
      assignments.add({
        ...row,
        'attachments': (row['attachments'] as List<Json>).map(Map<String, dynamic>.of).toList(),
      });
    }
  }

  /// Checks the documents, then writes the journal into the entry being saved.
  void write(Json data) {
    for (final Json a in [
      ...attachments,
      for (final b in extraContents) ...b.attachments,
      for (final task in assignments) ...task['attachments'] as List<Json>,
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
    data['contentOps'] = rich.document.toDelta().toJson();
    data['content'] = rich.document.toPlainText().replaceFirst(
      RegExp(r'\n$'),
      '',
    );
    data['categoryDrafts'] = categoryDrafts;
    data['lessonTitle'] = title.text.trim();
    if (primaryId != null) {
      data['contentId'] = primaryId;
    } else {
      data.remove('contentId');
    }
    data['attachments'] = attachments;
    if (old.containsKey('additionalContents') || extraContents.isNotEmpty || retiredBlocks.isNotEmpty) {
      data['additionalContents'] = [
        for (final b in extraContents) b.toJson(),
      ];
    }
    data['assignments'] = assignments.where((r) => r['text'].toString().trim().isNotEmpty).toList();
    data['homework'] = (data['assignments'] as List<dynamic>).map((r) => r['text']).join('\n\n');
  }

  /// Releases the editors.
  void dispose() {
    rich.dispose();
    title.dispose();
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
    this.lines = 1,
    this.readOnly = false,
    this.hint,
  });

  /// Text being edited.
  final TextEditingController controller;

  /// Field label.
  final String label;

  /// Number of lines shown; more than one allows line breaks.
  final int lines;

  /// Whether the text can only be read.
  final bool readOnly;

  /// Example shown while the field is empty.
  final String? hint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: lines == 1
        ? FTextField(
            control: FTextFieldControl.managed(controller: controller),
            readOnly: readOnly,
            label: Text(label),
            hint: hint,
            textCapitalization: TextCapitalization.sentences,
          )
        : FTextField.multiline(
            control: FTextFieldControl.managed(controller: controller),
            readOnly: readOnly,
            label: Text(label),
            hint: hint,
            minLines: lines,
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

  /// Start of the lesson, proposed as the first due date.
  final DateTime start;

  /// Entry the documents belong to.
  final String? itemId;

  /// Called when a file transfer starts or ends.
  final ValueChanged<bool> onBusy;

  @override
  ConsumerState<_LessonJournalSection> createState() => _LessonJournalSectionState();
}

class _LessonJournalSectionState extends ConsumerState<_LessonJournalSection> {
  /// Records a type chosen for the content [key] whose PRONOTE type is [original].
  void chooseCategory(String key, String original, String? value) => setState(() {
    final Map<String, dynamic> drafts = widget.draft.categoryDrafts;
    if (widget.draft.categoryBlocks.length <= 1 || drafts['single'] == value) {
      drafts.remove('single');
    }
    if (value == null || value.isEmpty || value == original) {
      drafts.remove(key);
    } else {
      drafts[key] = value;
    }
  });

  @override
  Widget build(BuildContext context) {
    final _LessonJournalDraft draft = widget.draft;
    final bool readOnly = draft.readOnly;
    final Workspace workspace = ref.read(workspaceProvider);
    final List<Map<dynamic, dynamic>> blocks = draft.categoryBlocks.isEmpty
        ? [
            {'key': 'single', 'name': ''},
          ]
        : draft.categoryBlocks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.heading,
        if (readOnly) ...[
          FAlert(
            icon: const Icon(FLucideIcons.lock),
            title: Text(translations.editor.journalUnavailable),
            subtitle: Text(translations.editor.journalUnavailableHint),
          ),
          const SizedBox(height: 14),
        ],
        _EditorField(controller: draft.title, label: translations.editor.lessonTitle, readOnly: readOnly),
        if (!readOnly && draft.categoryBlocks.length > 1 && draft.categoryDrafts['single'] != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              translations.editor.plannedCategory(single: draft.categoryDrafts['single'] as Object),
              style: TextStyle(color: context.palette.muted),
            ),
          ),
        for (final (index, block) in blocks.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _CategoryField(
              draft: draft,
              block: block,
              index: index,
              onChanged: (value) => chooseCategory(block['key'] as String, block['name'] as String? ?? '', value),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(translations.common.lessonContent, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        LessonBodyEditor(controller: draft.rich),
        LessonFiles(
          rows: draft.attachments,
          workspace: workspace,
          readOnly: readOnly,
          itemId: widget.itemId,
          onBusy: widget.onBusy,
        ),
        if (draft.primaryId != null && !readOnly)
          FButton(
            variant: FButtonVariant.ghost,
            child: Text(translations.editor.removeContent),
            onPress: () => setState(() {
              draft.primaryId = null;
              draft.title.clear();
              draft.rich.clear();
              draft.attachments.clear();
            }),
          ),
        for (final (index, block) in draft.extraContents.indexed)
          _ExtraContent(
            key: ObjectKey(block),
            block: block,
            number: index + 2,
            readOnly: readOnly,
            itemId: widget.itemId,
            workspace: workspace,
            onBusy: widget.onBusy,
            onRemove: () => setState(() {
              draft.extraContents.remove(block);
              draft.retiredBlocks.add(block);
            }),
          ),
        if (!readOnly)
          FButton(
            variant: FButtonVariant.outline,
            child: Text(translations.editor.addContent),
            onPress: () => setState(() => draft.extraContents.add(_BlockDraft(row: {}, locked: false))),
          ),
        SectionLabel(text: translations.common.homework),
        for (final task in draft.assignments)
          _AssignmentEditor(
            key: ObjectKey(task),
            task: task,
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
              () => draft.assignments.add({'text': '', 'attachments': <Json>[]}),
            ),
            child: Text(translations.editor.addAssignment),
          ),
      ],
    );
  }
}

/// The PRONOTE type of one content of the lesson.
class _CategoryField extends StatelessWidget {
  /// Creates the select of [block].
  const _CategoryField({
    required this.draft,
    required this.block,
    required this.index,
    required this.onChanged,
  });

  /// Journal being edited.
  final _LessonJournalDraft draft;

  /// Content and its PRONOTE type.
  final Map<dynamic, dynamic> block;

  /// Position of the content in the lesson.
  final int index;

  /// Called with the chosen type.
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final key = block['key'] as String;
    final List<Map<dynamic, dynamic>> blocks = draft.categoryBlocks;
    final Map<String, dynamic> drafts = draft.categoryDrafts;
    final String original = block['name'] as String? ?? '';
    final String selected = draft.readOnly ? original : drafts[key] as String? ?? (blocks.length <= 1 ? drafts['single'] as String? : null) ?? original;
    final names = <String>{
      if (original.isEmpty) '',
      ...draft.categoryNames,
      if (original.isNotEmpty) original,
      if (selected.isNotEmpty) selected,
    };
    final String caption = blocks.length <= 1
        ? translations.editor.contentType
        : block['title'] == '' || block['title'] == null
        ? translations.editor.contentTypeNumber(index: index + 1)
        : translations.editor.contentTypeTitled(index: index + 1, title: block['title'] as Object);
    return FSelect<String>(
      key: ValueKey(('category', key, selected)),
      label: Text(caption),
      enabled: !draft.readOnly && blocks.where((b) => b['key'] == key).length <= 1,
      items: {
        for (final name in names) name.isEmpty ? (draft.readOnly ? translations.common.notProvided : translations.editor.chooseType) : name: name,
      },
      control: FSelectControl.managed(
        initial: selected,
        onChange: onChanged,
      ),
    );
  }
}

/// A content after the first one, with its title, text and documents.
class _ExtraContent extends StatelessWidget {
  /// Creates the editor of [block].
  const _ExtraContent({
    super.key,
    required this.block,
    required this.number,
    required this.readOnly,
    required this.itemId,
    required this.workspace,
    required this.onBusy,
    required this.onRemove,
  });

  /// Content being edited.
  final _BlockDraft block;

  /// Number of the content in the lesson, from 2.
  final int number;

  /// Whether PRONOTE refuses edits for this lesson.
  final bool readOnly;

  /// Entry the documents belong to.
  final String? itemId;

  /// Notebook used to read and send files.
  final Workspace workspace;

  /// Called when a file transfer starts or ends.
  final ValueChanged<bool> onBusy;

  /// Removes the content from the lesson.
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionLabel(text: translations.common.contentNumber(index: number)),
      FTextField(
        control: FTextFieldControl.managed(controller: block.title),
        readOnly: readOnly,
        label: Text(translations.editor.contentTitle),
      ),
      LessonBodyEditor(controller: block.body),
      LessonFiles(
        rows: block.attachments,
        workspace: workspace,
        itemId: itemId,
        readOnly: readOnly,
        onBusy: onBusy,
      ),
      if (!readOnly)
        FButton(
          variant: FButtonVariant.ghost,
          onPress: onRemove,
          child: Text(translations.editor.removeContent),
        ),
    ],
  );
}

/// One homework, with its instructions, due date and documents.
class _AssignmentEditor extends StatefulWidget {
  /// Creates the editor of [task].
  const _AssignmentEditor({
    super.key,
    required this.task,
    required this.readOnly,
    required this.start,
    required this.itemId,
    required this.workspace,
    required this.onBusy,
    required this.onRemove,
  });

  /// Homework, edited in place.
  final Json task;

  /// Whether PRONOTE refuses edits for this lesson.
  final bool readOnly;

  /// Start of the lesson, proposed as the first due date.
  final DateTime start;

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
  /// Asks for the due date, starting from the current one or the lesson day.
  Future<void> chooseDue() async {
    final DateTime? picked = await pickDate(
      context,
      _dueDate(widget.task['due'] as String?) ?? widget.start,
    );
    if (picked != null && mounted) {
      setState(() => widget.task['due'] = DateFormat('dd/MM/yyyy').format(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final Json task = widget.task;
    final bool readOnly = widget.readOnly;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FTextField.multiline(
                  control: FTextFieldControl.managed(
                    initial: TextEditingValue(text: (task['text'] ?? '') as String),
                    onChange: (v) => task['text'] = v.text,
                  ),
                  readOnly: readOnly,
                  minLines: 2,
                  label: Text(translations.editor.assignmentText),
                  description: !readOnly || task['due'] == null ? null : Text(translations.editor.dueOn(due: task['due'] as Object)),
                ),
                if (!readOnly)
                  FButton(
                    variant: FButtonVariant.ghost,
                    onPress: chooseDue,
                    child: Text(
                      task['due'] == null ? translations.editor.chooseDue : translations.editor.dueOn(due: task['due'] as Object),
                    ),
                  ),
                if (!readOnly || (task['attachments'] as List<dynamic>).isNotEmpty)
                  LessonFiles(
                    rows: task['attachments'] as List<Json>,
                    workspace: widget.workspace,
                    itemId: widget.itemId,
                    readOnly: readOnly,
                    onBusy: widget.onBusy,
                  ),
              ],
            ),
          ),
          if (!readOnly)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: IconAction(
                icon: FLucideIcons.x,
                label: translations.editor.removeAssignment,
                onPress: widget.onRemove,
              ),
            ),
        ],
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
    final List<Json> work = courseAssignments(previous.data);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: FAccordion(
        children: [
          FAccordionItem(
            title: Text(
              translations.editor.previousLesson(start: DateFormat('d MMM', 'fr_FR').format(previous.start!)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  previous.data['lessonTitle'] as String? ?? previous.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (lessonBody(previous.data).isNotEmpty) Text(lessonBody(previous.data)),
                if (work.isNotEmpty)
                  Text(
                    translations.common.homework,
                    style: TextStyle(
                      color: context.palette.espresso,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                for (final task in work)
                  Text(
                    '• ${task['text']}${task['due'] == null ? '' : ' · ${task['due']}'}',
                  ),
                if (lessonBody(previous.data).isEmpty && work.isEmpty)
                  Text(
                    translations.editor.noLessonContent,
                    style: TextStyle(color: context.palette.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BlockDraft {
  _BlockDraft({required Json row, required bool locked})
    : id = row['id'] as String?,
      title = TextEditingController(text: (row['title'] ?? '') as String?),
      body = lessonController({
        'contentOps': row['ops'],
        'content': (row['ops'] as List? ?? []).map((o) => o['insert']).join().replaceFirst(RegExp(r'\n$'), ''),
      })..readOnly = locked,
      attachments = [
        for (final a in row['attachments'] as List? ?? []) Map<String, dynamic>.from(a as Map<dynamic, dynamic>),
      ];
  final String? id;
  final TextEditingController title;
  final q.QuillController body;
  final List<Json> attachments;
  Json toJson() => {
    if (id != null) 'id': id,
    'title': title.text.trim(),
    'ops': body.document.toDelta().toJson(),
    'attachments': attachments,
  };
  void dispose() {
    title.dispose();
    body.dispose();
  }
}

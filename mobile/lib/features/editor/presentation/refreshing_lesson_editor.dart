part of 'entry_editor.dart';

/// Result of an editor's background read from its linked teacher account.
typedef LessonObservation = ({Entry entry, String? notice, String? portal});

/// Opens the stored lesson immediately and replaces a pristine form when its fresh revision arrives.
class RefreshingLessonEditor extends StatefulWidget {
  /// Starts with [entry] while [read] retrieves the teacher's current journal.
  const RefreshingLessonEditor({super.key, required this.entry, required this.read, required this.day});

  /// Last version stored on this device.
  final Entry entry;

  /// Scoped read started when the teacher opens this lesson.
  final Future<LessonObservation> read;

  /// Agenda date from which the editor was opened.
  final DateTime day;

  @override
  State<RefreshingLessonEditor> createState() => _RefreshingLessonEditorState();
}

class _RefreshingLessonEditorState extends State<RefreshingLessonEditor> {
  /// Carry the reading position between successive revisions of this open lesson.
  final TrackingScrollController _scroll = TrackingScrollController(keepScrollOffset: false);
  GlobalKey<_EntryEditorState> form = GlobalKey<_EntryEditorState>();
  late Entry displayed = widget.entry;
  LessonObservation? observation;

  @override
  void initState() {
    super.initState();
    widget.read.then((result) {
      if (!mounted) {
        return;
      }
      setState(() {
        observation = result;
        if (result.entry.generation != displayed.generation && !(form.currentState?.hasActiveLessonDraft ?? false)) {
          displayed = result.entry;
          form = GlobalKey<_EntryEditorState>();
        }
      });
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EntryEditor(
    key: form,
    scrollController: _scroll,
    entry: displayed,
    initialKind: displayed.kind,
    day: widget.day,
    reconcileRead: true,
    reconnectPortal: observation?.portal,
    notice: observation?.notice,
  );
}

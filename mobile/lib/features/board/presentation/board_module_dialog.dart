import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/board/domain/board_draw.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/board/presentation/board_activities.dart';
import 'package:cafe_latte/features/board/presentation/board_page.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show DateUtils;
import 'package:uuid/uuid.dart';

/// Creates or changes one module of a class screen, and returns it once confirmed.
class BoardModuleDialog extends StatefulWidget {
  /// Edits [current], or a new module of [type] when it is null.
  const BoardModuleDialog({
    super.key,
    required this.type,
    this.current,
    required this.animation,
    required this.columns,
    required this.grid,
    required this.links,
  });

  /// Links of the notebook offered to a QR code.
  final List<Entry> links;

  /// Maximum number of grid columns this module can span.
  final int columns;

  /// Enables grid-specific placement controls.
  final bool grid;

  /// Kind of module, one of [boardModuleTypes].
  final String type;

  /// Module being changed, or null for a new one.
  final BoardModule? current;

  /// Opening animation of the dialog.
  final Animation<double> animation;
  @override
  State<BoardModuleDialog> createState() => _BoardModuleDialogState();
}

class _BoardModuleDialogState extends State<BoardModuleDialog> {
  late final field = TextEditingController(
    text: (widget.type == 'timer' ? '${widget.current?['minutes'] ?? 5}' : widget.current?['text'] ?? '') as String?,
  );

  /// Grid choices are committed together with the module content.
  late int span = (widget.current?.span ?? 1).clamp(1, widget.columns);
  late String voice = widget.current?['voice'] as String? ?? 'silent';
  late bool newRow = widget.current?.newRow == true;

  /// Whether this clock includes seconds in its time display.
  late bool showSeconds = widget.current?['showSeconds'] == true;

  /// Seconds to add to the whole minutes of a timer's starting duration.
  late final timerRemainder = TextEditingController(text: '${widget.current?['seconds'] ?? 0}');

  /// Address of a QR code.
  late final url = TextEditingController(text: widget.current?['url'] as String? ?? '');

  /// Number of groups, or of members per group.
  late final amount = TextEditingController(text: '${widget.current?['groupValue'] ?? 4}');
  late String groupBy = widget.current?['groupBy'] as String? ?? 'count';
  late DateTime day = parseDay(widget.current?['date']) ?? DateUtils.dateOnly(clock.now()).add(const Duration(days: 7));
  String? error;
  @override
  void dispose() {
    field.dispose();
    timerRemainder.dispose();
    url.dispose();
    amount.dispose();
    super.dispose();
  }

  void submit() {
    final int? minutes = field.text.trim().isEmpty ? 0 : int.tryParse(field.text.trim());
    final int? seconds = timerRemainder.text.trim().isEmpty ? 0 : int.tryParse(timerRemainder.text.trim());
    final int? groupValue = int.tryParse(amount.text.trim());
    final Uri? address = Uri.tryParse(url.text.trim());
    final String? problem = switch (widget.type) {
      'timer' when !validTimerDuration(minutes, seconds) => translations.board.timerRange,
      'instruction' when field.text.trim().isEmpty => translations.board.instructionRequired,
      'groups' when groupValue == null || groupValue < 2 || groupValue > 30 => translations.board.groupValueRange,
      'qr' when address == null || !['http', 'https'].contains(address.scheme) || address.host.isEmpty || url.text.trim().length > 2000 => translations.board.qrInvalid,
      _ => null,
    };
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    final String text = field.text.trim();
    Navigator.pop(
      context,
      BoardModule({
        ...?widget.current,
        'id': widget.current?.id ?? const Uuid().v4(),
        'type': widget.type,
        if (widget.grid && widget.columns > 1) 'span': span,
        if (widget.grid) 'newRow': newRow,
        if (widget.type == 'voice') 'voice': voice,
        if (widget.type == 'draw') 'drawn': drawRound(field.text, (widget.current?['drawn'] as List? ?? []).cast<String>()).selected,
        if (['instruction', 'draw', 'steps', 'groups', 'countdown', 'qr'].contains(widget.type)) 'text': text,
        if (widget.type == 'clock' || widget.type == 'analog') 'showSeconds': showSeconds,
        if (widget.type == 'timer') ...{'minutes': minutes, 'seconds': seconds},
        if (widget.type == 'countdown') 'date': formatDay(day),
        if (widget.type == 'qr') 'url': url.text.trim(),
        if (widget.type == 'groups') ...{'groupBy': groupBy, 'groupValue': groupValue},
      }),
    );
  }

  @override
  Widget build(BuildContext context) => FDialog(
    animation: widget.animation,
    builder: (context, style) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(LatteSpace.xxl, LatteSpace.xxl, LatteSpace.xxl, LatteSpace.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Text(
            moduleNames[widget.type]!,
            style: display.copyWith(fontSize: LatteTextSize.title),
          ),
          if (widget.type == 'clock' || widget.type == 'analog')
            FCheckbox(
              label: Text(translations.board.showSeconds),
              description: Text(widget.type == 'clock' ? translations.board.clockHint : translations.board.analogHint),
              value: showSeconds,
              onChange: (value) => setState(() => showSeconds = value),
            )
          else if (widget.type == 'timer') ...[
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: FTextField(
                    control: FTextFieldControl.managed(controller: field),
                    label: Text(translations.board.timerMinutes),
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                Expanded(
                  child: FTextField(
                    control: FTextFieldControl.managed(controller: timerRemainder),
                    label: Text(translations.board.timerSeconds),
                    keyboardType: TextInputType.number,
                    onSubmit: (_) => submit(),
                  ),
                ),
              ],
            ),
            if (error != null) Text(error!, style: TextStyle(color: context.theme.colors.destructive)),
          ] else if (widget.type == 'voice')
            FSelect<String>(
              label: Text(translations.board.voice),
              items: {for (final level in voiceLabels.entries) level.value: level.key},
              control: FSelectControl.managed(initial: voice, onChange: (value) => setState(() => voice = value ?? voice)),
            )
          else if (widget.type == 'stopwatch' || widget.type == 'lesson')
            Text(
              widget.type == 'stopwatch' ? translations.board.stopwatchHint : translations.board.lessonHint,
              style: TextStyle(color: LattePalette.light.muted),
            )
          else if (widget.type == 'countdown') ...[
            FTextField(
              control: FTextFieldControl.managed(controller: field),
              label: Text(translations.board.countdownEvent),
              hint: translations.board.countdownEventHint,
              maxLength: 120,
            ),
            FDateField.calendar(
              label: Text(translations.board.countdownDate),
              selectionControl: FDateSelectionControl.managedSingle(
                initial: DateTime.utc(day.year, day.month, day.day),
                onChange: (value) {
                  if (value != null) {
                    day = DateTime(value.year, value.month, value.day);
                  }
                },
              ),
            ),
          ] else if (widget.type == 'qr') ...[
            if (widget.links.isNotEmpty)
              FSelect<String>(
                label: Text(translations.board.qrLink),
                items: {
                  translations.board.qrOther: '',
                  for (final Entry link in widget.links) link.title: link.id,
                },
                control: FSelectControl.managed(
                  initial: widget.links.where((link) => link.data['url'] == url.text).firstOrNull?.id ?? '',
                  onChange: (id) {
                    final Entry? link = widget.links.where((link) => link.id == id).firstOrNull;
                    if (link != null) {
                      setState(() {
                        url.text = link.data['url'] as String;
                        field.text = link.title;
                      });
                    }
                  },
                ),
              ),
            FTextField(
              control: FTextFieldControl.managed(controller: url),
              label: Text(translations.board.qrAddress),
              hint: 'https://',
              keyboardType: TextInputType.url,
              error: error == null ? null : Text(error!),
            ),
            FTextField(
              control: FTextFieldControl.managed(controller: field),
              label: Text(translations.board.qrCaption),
              maxLength: 120,
            ),
          ] else if (widget.type == 'groups') ...[
            FTextField.multiline(
              maxLength: 3000,
              control: FTextFieldControl.managed(controller: field),
              label: Text(translations.board.groupsRoster),
            ),
            FSelect<String>(
              label: Text(translations.board.groupBy),
              items: {translations.board.groupByCount: 'count', translations.board.groupBySize: 'size'},
              control: FSelectControl.managed(initial: groupBy, onChange: (value) => setState(() => groupBy = value ?? groupBy)),
            ),
            FTextField(
              control: FTextFieldControl.managed(controller: amount),
              label: Text(groupBy == 'size' ? translations.board.groupSize : translations.board.groupCount),
              keyboardType: TextInputType.number,
              error: error == null ? null : Text(error!),
            ),
          ] else
            FTextField.multiline(
              maxLength: 3000,
              control: FTextFieldControl.managed(controller: field),
              label: Text(switch (widget.type) {
                'draw' => translations.board.roster,
                'steps' => translations.board.stepsText,
                _ => translations.board.instructionText,
              }),
              error: error == null ? null : Text(error!),
            ),
          if (widget.grid && widget.columns > 1) ...[
            FSelect<int>(
              label: Text(translations.board.width),
              items: {for (int i = 1; i <= widget.columns; i++) (i == 1 ? translations.board.oneColumn : translations.board.columnCount(count: i)): i},
              control: FSelectControl.managed(initial: span, onChange: (value) => setState(() => span = value ?? span)),
            ),
            FCheckbox(label: Text(translations.board.newRow), value: newRow, onChange: (value) => setState(() => newRow = value)),
          ],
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
                child: Text(translations.board.confirm),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

part of 'entry_editor.dart';

/// Names a reminder given in minutes before the event, using days or hours when they are exact.
String reminderLabel(int n) => n == 0
    ? translations.editor.reminderAtStart
    : n == 1440
    ? translations.editor.reminderDayBefore
    : n == 4320
    ? translations.editor.reminderThreeDays
    : n % 1440 == 0
    ? translations.editor.reminderDays(n: n ~/ 1440)
    : n % 60 == 0
    ? translations.editor.reminderHours(n: n ~/ 60)
    : translations.editor.reminderMinutes(n: n);

class _ReminderDialog extends StatefulWidget {
  const _ReminderDialog({required this.animation});
  final Animation<double> animation;
  @override
  State<_ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<_ReminderDialog> {
  String amount = '2';
  int unit = 60;
  @override
  Widget build(BuildContext context) {
    final int value = (int.tryParse(amount) ?? 0) * unit;
    final bool valid = value >= 1 && value <= 43200;
    return FDialog(
      animation: widget.animation,
      builder: (context, style) => Padding(
        padding: const EdgeInsets.fromLTRB(LatteSpace.xxl, LatteSpace.xxl, LatteSpace.xxl, LatteSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Text(translations.editor.customReminder, style: display.copyWith(fontSize: LatteTextSize.title)),
            FTextField(
              control: FTextFieldControl.managed(
                initial: TextEditingValue(text: amount),
                onChange: (v) => setState(() => amount = v.text),
              ),
              label: Text(translations.editor.reminderDelay),
              keyboardType: TextInputType.number,
              error: valid
                  ? null
                  : Text(
                      translations.editor.reminderRange,
                    ),
            ),
            Segmented<int>(
              label: translations.editor.unit,
              values: {1: translations.editor.minutes, 60: translations.editor.hours, 1440: translations.editor.days},
              value: unit,
              onChanged: (v) => setState(() => unit = v),
            ),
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
                  onPress: valid ? () => Navigator.pop(context, value) : null,
                  child: Text(translations.editor.choose),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

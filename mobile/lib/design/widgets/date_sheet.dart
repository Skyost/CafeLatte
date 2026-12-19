import 'package:cafe_latte/design/widgets/latte_sheet.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Picks a day in a calendar sheet rising from the bottom, wide enough for the whole week.
/// The calendar works on UTC dates, the app on local ones.
Future<DateTime?> pickDate(BuildContext context, DateTime initial) {
  final utc = DateTime.utc(initial.year, initial.month, initial.day);
  return showFSheet<DateTime>(
    context: context,
    side: FLayout.btt,
    mainAxisMaxRatio: .9,
    builder: (context) => LatteActionSheet(
      title: translations.common.goToDate,
      icon: FLucideIcons.calendarDays,
      children: [
        FCalendar.grid(
          selectionControl: FDateSelectionControl.managedSingle(initial: utc),
          control: FGridCalendarControl(initial: utc, today: clock.now().toUtc()),
          onDayPress: (d) => Navigator.pop(context, DateTime(d.year, d.month, d.day)),
        ),
        FButton(
          variant: .outline,
          onPress: () {
            final DateTime now = clock.now();
            Navigator.pop(context, DateTime(now.year, now.month, now.day));
          },
          child: Text(translations.common.today),
        ),
      ],
    ),
  );
}

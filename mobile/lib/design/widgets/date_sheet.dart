import 'package:cafe_latte/design/theme/app_theme.dart';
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
    mainAxisMaxRatio: null,
    builder: (context) => DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.page,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(LatteRadius.xl)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(LatteSpace.lg, LatteSpace.xl, LatteSpace.lg, LatteSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(translations.common.goToDate, style: display.copyWith(fontSize: LatteTextSize.title)),
              const SizedBox(height: LatteSpace.md),
              FCalendar.grid(
                selectionControl: FDateSelectionControl.managedSingle(
                  initial: utc,
                ),
                control: FGridCalendarControl(
                  initial: utc,
                  today: clock.now().toUtc(),
                ),
                onDayPress: (d) => Navigator.pop(context, DateTime(d.year, d.month, d.day)),
              ),
              const SizedBox(height: LatteSpace.sm),
              FButton(
                variant: FButtonVariant.outline,
                onPress: () {
                  final DateTime now = clock.now();
                  Navigator.pop(
                    context,
                    DateTime(now.year, now.month, now.day),
                  );
                },
                child: Text(translations.common.today),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

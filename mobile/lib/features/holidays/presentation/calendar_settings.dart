import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/features/holidays/data/school_holidays.dart';
import 'package:cafe_latte/features/holidays/domain/school_holidays_providers.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

/// Opens the school and public calendars used for agenda annotations.
class CalendarSettings extends StatelessWidget {
  /// Creates the agenda calendar settings button.
  const CalendarSettings({super.key, required this.hasZone});

  /// Whether a vacation zone has already been chosen on this device.
  final bool hasZone;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: FButton(
      variant: FButtonVariant.ghost,
      mainAxisSize: MainAxisSize.min,
      prefix: const Icon(FLucideIcons.calendarDays),
      onPress: () => showLatteDialog<void>(
        context,
        title: translations.holidays.calendar,
        body: Consumer(
          builder: (context, ref, _) {
            final String? zone = ref.watch(holidayZoneProvider);
            return Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                FSelect<String>(
                  label: Text(translations.holidays.vacations),
                  items: {translations.holidays.off: '', for (final name in holidayZones) name: name},
                  control: FSelectControl.managed(initial: zone ?? '', onChange: (v) => ref.read(holidayZoneProvider.notifier).choose(v == '' ? null : v)),
                ),
                FSelect<String>(
                  label: Text(translations.holidays.publicDays),
                  items: {
                    translations.holidays.automatic(territory: publicHolidayTerritories[territoryForZone(zone)]!): 'auto',
                    for (final entry in publicHolidayTerritories.entries) entry.value: entry.key,
                    translations.holidays.off: 'off',
                  },
                  control: FSelectControl.managed(
                    initial: ref.watch(holidayTerritoryProvider),
                    onChange: (v) {
                      if (v != null) {
                        ref.read(holidayTerritoryProvider.notifier).choose(v);
                      }
                    },
                  ),
                ),
                if (zone != null && ref.watch(schoolHolidaysProvider(zone)).hasError) Text(translations.holidays.unavailable),
                if (ref.watch(publicHolidaysProvider).hasError) Text(translations.holidays.publicUnavailable),
              ],
            );
          },
        ),
        actions: (context) => [FButton(onPress: () => Navigator.pop(context), child: Text(translations.common.done))],
      ),
      child: Text(hasZone ? translations.holidays.calendar : translations.holidays.chooseZone),
    ),
  );
}

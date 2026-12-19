import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/features/holidays/data/school_holidays.dart';
import 'package:cafe_latte/features/holidays/domain/school_holidays_providers.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

/// Chooses the school and public calendars used for agenda annotations.
class CalendarSettings extends ConsumerWidget {
  /// Creates the calendar preference of the settings.
  const CalendarSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? zone = ref.watch(holidayZoneProvider);
    return SettingPanel(
      title: translations.holidays.calendar,
      hint: translations.holidays.hint,
      children: [
        FSelect<String>(
          label: Text(translations.holidays.vacations),
          items: {translations.holidays.off: '', for (final name in holidayZones) name: name},
          control: FSelectControl.managed(initial: zone ?? '', onChange: (v) => ref.read(holidayZoneProvider.notifier).choose(v == '' ? null : v)),
        ),
        if (zone != null && ref.watch(schoolHolidaysProvider(zone)).hasError) Text(translations.holidays.unavailable),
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
        if (ref.watch(publicHolidaysProvider).hasError) Text(translations.holidays.publicUnavailable),
      ],
    );
  }
}

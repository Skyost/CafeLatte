import 'package:cafe_latte/features/holidays/data/school_holidays.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

/// Holidays of a zone, downloaded once per launch from the public dataset.
///
/// A failed download is kept until the provider is invalidated, which is how the editor retries.
final FutureProviderFamily<List<SchoolHoliday>, String> schoolHolidaysProvider = FutureProvider.family<List<SchoolHoliday>, String>(
  (ref, zone) => fetchHolidays(ref.read(workspaceProvider).api.client, zone),
);

/// School zone used to skip holiday weeks when repeating lessons, remembered on this device.
final NotifierProvider<HolidayZone, String?> holidayZoneProvider = NotifierProvider<HolidayZone, String?>(HolidayZone.new);

/// The holiday zone chosen on this device, or null to ignore holidays.
class HolidayZone extends Notifier<String?> {
  @override
  String? build() => ref.watch(workspaceProvider.select((w) => w.ready)) ? ref.read(workspaceProvider).store.holidayZone : null;

  /// Remembers [zone], or null to ignore holidays.
  void choose(String? zone) {
    ref.read(workspaceProvider).store.setHolidayZone(zone);
    state = zone;
  }
}

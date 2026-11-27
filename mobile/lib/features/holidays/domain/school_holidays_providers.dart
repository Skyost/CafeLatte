import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/holidays/data/school_holidays.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

/// Holidays of a zone, downloaded once per launch from the public dataset.
///
/// A failed download is kept until the provider is invalidated, which is how the editor retries.
final FutureProviderFamily<List<SchoolHoliday>, String> schoolHolidaysProvider = FutureProvider.family<List<SchoolHoliday>, String>(
  (ref, zone) async {
    final Workspace workspace = ref.read(workspaceProvider);
    final Json records = await fetchCalendar(workspace.api.client, workspace.store, 'school.$zone', holidayQuery(zone, DateTime.now()));
    return readHolidays(records['results']);
  },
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

/// Territories covered by the official French public holiday calendar.
const publicHolidayTerritories = {
  'metropole': 'Métropole',
  'alsace-moselle': 'Alsace-Moselle',
  'guadeloupe': 'Guadeloupe',
  'guyane': 'Guyane',
  'martinique': 'Martinique',
  'mayotte': 'Mayotte',
  'nouvelle-caledonie': 'Nouvelle Calédonie',
  'polynesie-francaise': 'Polynésie',
  'la-reunion': 'Réunion',
  'saint-barthelemy': 'Saint-Barthélemy',
  'saint-martin': 'Saint-Martin',
  'saint-pierre-et-miquelon': 'Saint Pierre et Miquelon',
  'wallis-et-futuna': 'Wallis et Futuna',
};

/// Match overseas schools to their territory and use the national calendar elsewhere.
String territoryForZone(String? zone) => publicHolidayTerritories.entries.where((e) => e.value == zone).firstOrNull?.key ?? 'metropole';

/// Territory used for public holidays independently of the school vacation zone.
final holidayTerritoryProvider = NotifierProvider<HolidayTerritory, String>(HolidayTerritory.new);

/// Persists the public holiday selection across launches.
class HolidayTerritory extends Notifier<String> {
  @override
  String build() => ref.watch(workspaceProvider.select((w) => w.ready)) ? ref.read(workspaceProvider).store.holidayTerritory : 'auto';

  /// Apply an explicit territory, use the school zone, or turn public holidays off.
  void choose(String territory) {
    ref.read(workspaceProvider).store.setHolidayTerritory(territory);
    state = territory;
  }
}

/// Civil dates are indexed by local ISO calendar day, independently of UTC offsets.
final publicHolidaysProvider = FutureProvider<Map<String, String>>((ref) async {
  final String selection = ref.watch(holidayTerritoryProvider);
  if (selection == 'off' || !ref.watch(workspaceProvider.select((w) => w.ready))) {
    return {};
  }
  final String? zone = ref.watch(holidayZoneProvider);
  final String territory = selection == 'auto' ? territoryForZone(zone) : selection;
  final Workspace workspace = ref.read(workspaceProvider);
  final Json records = await fetchCalendar(workspace.api.client, workspace.store, 'public.$territory', Uri.https('calendrier.api.gouv.fr', '/jours-feries/$territory.json'));
  return records.cast<String, String>();
});

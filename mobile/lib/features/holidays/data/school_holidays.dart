import 'dart:convert';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:http/http.dart' as http;

/// School zones published by the French education ministry, in the wording of its open data.
const holidayZones = [
  'Zone A',
  'Zone B',
  'Zone C',
  'Corse',
  'Guadeloupe',
  'Guyane',
  'Martinique',
  'Mayotte',
  'Nouvelle Calédonie',
  'Polynésie',
  'Réunion',
  'Saint Pierre et Miquelon',
  'Wallis et Futuna',
];

/// A period without lessons: classes stop at [start] and resume at [end].
class SchoolHoliday {
  /// Creates a holiday period.
  const SchoolHoliday({required this.name, required this.start, required this.end});

  /// Name published by the ministry.
  final String name;

  /// First day without lessons.
  final DateTime start;

  /// Day lessons resume.
  final DateTime end;

  /// Whether a lesson starting at this instant falls during the period.
  bool covers(DateTime instant) => !instant.isBefore(start) && instant.isBefore(end);
}

/// Address of the ministry's records for one zone, from the school year in progress onwards.
/// The web notebook reads the same dataset through its server.
Uri holidayQuery(String zone, DateTime now) {
  final DateTime from = now.subtract(const Duration(days: 400)).toUtc();
  final day = '${from.year}-${from.month.toString().padLeft(2, '0')}-${from.day.toString().padLeft(2, '0')}';
  return Uri.https(
    'data.education.gouv.fr',
    '/api/explore/v2.1/catalog/datasets/fr-en-calendrier-scolaire/records',
    {
      'select': 'description,start_date,end_date,population',
      // Each period is listed once per académie. Grouping keeps the answer within the limit.
      'group_by': 'description,start_date,end_date,population',
      'where': 'zones="$zone" and end_date >= date\'$day\'',
      'order_by': 'start_date',
      'limit': '100',
    },
  );
}

/// Keep the periods that concern pupils, once each, in chronological order.
List<SchoolHoliday> readHolidays(Object? records) {
  if (records is! List) {
    return [];
  }
  final periods = <String, SchoolHoliday>{};
  for (final Object? record in records as List<Object?>) {
    if (record is! Map) {
      continue;
    }
    final dynamic name = record['description'];
    final DateTime? start = DateTime.tryParse(record['start_date']?.toString() ?? '');
    final DateTime? end = DateTime.tryParse(record['end_date']?.toString() ?? '');
    final dynamic population = record['population'];
    if (name is! String || start == null || end == null) {
      continue;
    }
    if (population is String && population.startsWith('Enseignants')) {
      continue;
    }
    if (!end.isAfter(start)) {
      continue;
    }
    periods['$start$end'] = SchoolHoliday(name: name.trim(), start: start, end: end);
  }
  return periods.values.toList()..sort((a, b) => a.start.compareTo(b.start));
}

/// Holiday during which a lesson starting at this instant would fall, if any.
SchoolHoliday? holidayAt(DateTime instant, List<SchoolHoliday> holidays) {
  for (final holiday in holidays) {
    if (holiday.covers(instant)) {
      return holiday;
    }
  }
  return null;
}

/// Read the official calendar, retaining the last successful response on this device.
Future<Json> fetchCalendar(http.Client client, AgendaStore store, String key, Uri url) async {
  final Json? saved = store.cachedCalendar(key);
  final Json? records = saved?['records'] as Json?;
  if (records != null && DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(saved!['updated'] as int)) < const Duration(days: 1)) {
    return records;
  }
  try {
    final http.Response response = await client.get(url).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw FormatException(translations.holidays.unavailable);
    }
    final Json body = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    store.cacheCalendar(key, body);
    return body;
  } catch (_) {
    if (records != null) {
      return records;
    }
    rethrow;
  }
}

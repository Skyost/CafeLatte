import 'dart:convert';
import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:collection/collection.dart';
import 'package:sqlite3/sqlite3.dart';

/// SQLite-backed notebook, partitioned by instance and account for offline editing.
class AgendaStore {
  /// Open the local notebook tables if they do not yet exist.
  AgendaStore({required this.db}) {
    db.execute(
      'CREATE TABLE IF NOT EXISTS sync_positions(scope TEXT PRIMARY KEY, cursor INTEGER NOT NULL)',
    );
    db.execute(
      'CREATE TABLE IF NOT EXISTS preferences (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    );
    db.execute(
      'CREATE TABLE IF NOT EXISTS lesson_files(scope TEXT NOT NULL,id TEXT NOT NULL,bytes BLOB NOT NULL,sent INTEGER NOT NULL,PRIMARY KEY(scope,id))',
    );
    db.execute('''CREATE TABLE IF NOT EXISTS annual_copies (
      scope TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY(scope,id))''');
    db.execute('''CREATE TABLE IF NOT EXISTS entries (
      scope TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, revision INTEGER NOT NULL,
      deleted INTEGER NOT NULL, dirty INTEGER NOT NULL, generation INTEGER NOT NULL,
      conflict TEXT, PRIMARY KEY(scope, id))''');
    db.execute('CREATE INDEX IF NOT EXISTS pending_entries ON entries(scope, id) WHERE dirty=1');
  }

  /// SQLite connection owning the cached items and their synchronization cursors.
  final Database db;

  /// Identity last associated with this private cache.
  String? accountId(String scope) => db.select('SELECT value FROM preferences WHERE key=?', ['account.id.$scope']).firstOrNull?['value'] as String?;

  /// Bind this cache to a registration independently of its email address.
  void bindAccount(String scope, String id) => db.execute('INSERT OR REPLACE INTO preferences VALUES(?,?)', ['account.id.$scope', id]);

  /// Time of the last successful exchange with this notebook, even after reopening it.
  DateTime? lastSync(String scope) => DateTime.tryParse(db.select('SELECT value FROM preferences WHERE key=?', ['sync.time.$scope']).firstOrNull?['value'] as String? ?? '')?.toLocal();

  /// Record a successful notebook sync separately from any PRONOTE publication.
  void recordSync(String scope) => db.execute('INSERT OR REPLACE INTO preferences VALUES(?,?)', ['sync.time.$scope', clock.now().toUtc().toIso8601String()]);

  /// Erase this notebook's rows, pending uploads and preferences together.
  void eraseNotebook(String scope) {
    db.execute('BEGIN IMMEDIATE');
    try {
      for (final table in ['entries', 'lesson_files', 'sync_positions', 'annual_copies']) {
        db.execute('DELETE FROM $table WHERE scope=?', [scope]);
      }
      db.execute('DELETE FROM preferences WHERE key IN (?,?,?,?)', ['sync.time.$scope', 'account.id.$scope', 'calendar.types.$scope', 'calendar.warning.$scope']);
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Instance selected for sign-in on this device, independent of the active account.
  String? get preferredInstance => db.select("SELECT value FROM preferences WHERE key='auth.instance'").firstOrNull?['value'] as String?;

  /// Remember the sign-in destination across sessions and app restarts.
  void setPreferredInstance(String origin) => db.execute(
    "INSERT OR REPLACE INTO preferences VALUES('auth.instance', ?)",
    [origin],
  );

  /// Theme chosen on this device: `system`, `light` or `dark`.
  String get theme => db.select("SELECT value FROM preferences WHERE key='app.theme'").firstOrNull?['value'] as String? ?? 'system';

  /// Remember the theme chosen on this device.
  void setTheme(String theme) => db.execute("INSERT OR REPLACE INTO preferences VALUES('app.theme', ?)", [theme]);

  /// Last agenda range selected on this device.
  bool get weeklyAgenda => db.select("SELECT value FROM preferences WHERE key='agenda.range'").firstOrNull?['value'] == 'week';

  /// Persist the agenda range used when reopening the notebook.
  void setWeeklyAgenda(bool weekly) => db.execute(
    "INSERT OR REPLACE INTO preferences VALUES('agenda.range', ?)",
    [if (weekly) 'week' else 'day'],
  );

  /// Whether to omit consistently empty weekend days from the weekly view on this device.
  bool get hideEmptyWeekends => db.select("SELECT value FROM preferences WHERE key='agenda.hideEmptyWeekends'").firstOrNull?['value'] == 'true';

  /// Remember how the weekly timetable should display weekends.
  void setHideEmptyWeekends(bool hide) => db.execute("INSERT OR REPLACE INTO preferences VALUES('agenda.hideEmptyWeekends', ?)", [hide.toString()]);

  /// Public holiday territory preference, including automatic selection and disabled display.
  String get holidayTerritory => db.select("SELECT value FROM preferences WHERE key='holiday.territory'").firstOrNull?['value'] as String? ?? 'auto';

  /// Remember the territory used by the agenda.
  void setHolidayTerritory(String value) => db.execute("INSERT OR REPLACE INTO preferences VALUES('holiday.territory', ?)", [value]);

  /// Last successful calendar response for a zone, available offline.
  Json? cachedCalendar(String key) {
    final String? saved = db.select('SELECT value FROM preferences WHERE key=?', ['calendar.$key']).firstOrNull?['value'] as String?;
    return saved == null ? null : jsonDecode(saved) as Json;
  }

  /// Replace a cached calendar only after the download and parsing succeeded.
  void cacheCalendar(String key, Json records) => db.execute('INSERT OR REPLACE INTO preferences VALUES(?, ?)', [
    'calendar.$key',
    jsonEncode({'updated': clock.now().millisecondsSinceEpoch, 'records': records}),
  ]);

  /// School holiday zone chosen for repeated lessons, or null when holidays are ignored.
  String? get holidayZone => db.select("SELECT value FROM preferences WHERE key='holiday.zone'").firstOrNull?['value'] as String?;

  /// Remember the zone used to skip holiday weeks, or forget it with null.
  void setHolidayZone(String? zone) => zone == null
      ? db.execute("DELETE FROM preferences WHERE key='holiday.zone'")
      : db.execute(
          "INSERT OR REPLACE INTO preferences VALUES('holiday.zone', ?)",
          [zone],
        );

  /// Save attachment bytes and retain an existing successful upload marker.
  void cacheFile(
    String scope,
    String id,
    Uint8List bytes, {
    bool sent = false,
  }) {
    db.execute(
      'INSERT INTO lesson_files VALUES(?,?,?,?) ON CONFLICT(scope,id) DO UPDATE SET sent=MAX(sent,excluded.sent)',
      [scope, id, bytes, if (sent) 1 else 0],
    );
  }

  /// Read cached file bytes, optionally restricting the lookup to pending uploads.
  Uint8List? fileBytes(String scope, String id, {bool pendingOnly = false}) {
    final ResultSet rows = db.select(
      'SELECT bytes FROM lesson_files WHERE scope=? AND id=? ${pendingOnly ? 'AND sent=0' : ''}',
      [scope, id],
    );
    return rows.firstOrNull?['bytes'] as Uint8List?;
  }

  /// Read the current account's cached entries, including tombstones.
  List<Entry> list(String scope) => db.select('SELECT * FROM entries WHERE scope = ? ORDER BY id', [scope]).map(Entry.fromRow).toList();

  /// Decode only the rows eligible for upload, including pending deletions.
  List<Entry> uploads(String scope) => db
      .select(
        'SELECT * FROM entries WHERE scope=? AND dirty=1 AND conflict IS NULL ORDER BY id',
        [scope],
      )
      .map(Entry.fromRow)
      .toList();

  /// Count pending visible changes, including conflicts, without decoding the notebook.
  int pendingCount(String scope) =>
      db.select(
            r"SELECT COUNT(*) AS pending FROM entries WHERE scope=? AND dirty=1 AND json_extract(body, '$.sourceCalendarKind') IS NOT 'excluded'",
            [scope],
          ).single['pending']
          as int;

  /// Check for recoverable edits without loading their contents on the home screen.
  bool hasAnnualCopies(String scope) => db.select('SELECT 1 FROM annual_copies WHERE scope=? LIMIT 1', [scope]).isNotEmpty;

  /// Return offline edits set aside by the annual reset, separate from the upload queue.
  List<Entry> annualCopies(String scope) => db
      .select(
        '''SELECT id, body, 0 AS revision, 0 AS deleted,
      0 AS dirty, 0 AS generation, NULL AS conflict FROM annual_copies WHERE scope=? ORDER BY id''',
        [scope],
      )
      .map(Entry.fromRow)
      .toList();

  /// Discard just the copy that was reviewed, never a newer version or the server tombstone.
  void discardAnnualCopy(String scope, Entry copy) => db.execute(
    'DELETE FROM annual_copies WHERE scope=? AND id=? AND body=?',
    [scope, copy.id, jsonEncode(copy.data)],
  );

  /// Look up a single item within its account scope.
  Entry? get(String scope, String id) {
    final ResultSet rows = db.select('SELECT * FROM entries WHERE scope = ? AND id = ?', [
      scope,
      id,
    ]);
    return rows.isEmpty ? null : Entry.fromRow(rows.single);
  }

  /// Record a local edit only if the expected device generation is still current.
  void edit(
    String scope,
    String id,
    Json body, {
    required int? expectedGeneration,
    bool deleted = false,
  }) {
    final Entry? entry = get(scope, id);
    if (entry?.generation != expectedGeneration) {
      throw StateError(translations.notebook.entryChanged);
    }
    db.execute(
      '''INSERT INTO entries (scope,id,body,revision,deleted,dirty,generation)
      VALUES (?,?,?,0,?,1,1) ON CONFLICT(scope,id) DO UPDATE SET
      body=excluded.body, deleted=excluded.deleted, dirty=1, generation=generation+1''',
      [scope, id, jsonEncode(body), if (deleted) 1 else 0],
    );
  }

  /// Commit new occurrences together so that retrying a failed series cannot duplicate its first lessons.
  void createSeries(String scope, Map<String, Json> entries) {
    db.execute('BEGIN IMMEDIATE');
    try {
      for (final MapEntry(:key, :value) in entries.entries) {
        edit(scope, key, value, expectedGeneration: null);
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  void _replace(String scope, Json remote) {
    db.execute(
      '''INSERT INTO entries (scope,id,body,revision,deleted,dirty,generation)
      VALUES (?,?,?,?,?,0,1) ON CONFLICT(scope,id) DO UPDATE SET body=excluded.body,
      revision=excluded.revision, deleted=excluded.deleted, dirty=0, conflict=NULL, generation=generation+1''',
      [
        scope,
        remote['id'],
        jsonEncode(remote['data']),
        remote['revision'],
        if (remote['deleted'] as bool) 1 else 0,
      ],
    );
  }

  /// Get the last incremental cursor committed for this account.
  int position(String scope) =>
      db.select('SELECT cursor FROM sync_positions WHERE scope=?', [
            scope,
          ]).firstOrNull?['cursor']
          as int? ??
      0;

  /// Apply one page and its cursor atomically, keeping pending edits after a server reset.
  void receivePage(String scope, Json page, int after) {
    db.execute('BEGIN');
    try {
      if (position(scope) != after) {
        db.execute('ROLLBACK');
        return;
      }
      if (page['reset'] == true) {
        // A restored server can have lower revisions. Keep pending local edits.
        db.execute('DELETE FROM entries WHERE scope=? AND dirty=0', [scope]);
        db.execute(
          'UPDATE entries SET revision=0, conflict=NULL WHERE scope=? AND dirty=1',
          [scope],
        );
      }
      for (final row in page['items'] as List) {
        receive(scope, row as Json);
      }
      if (page['cursor'] is int) {
        db.execute(
          'INSERT OR REPLACE INTO sync_positions(scope,cursor) VALUES(?,?)',
          [scope, page['cursor']],
        );
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Merge a remote item, retaining concurrent local changes for conflict resolution.
  void receive(String scope, Json remote) {
    final Entry? entry = get(scope, remote['id'] as String);
    if (entry == null) {
      _replace(scope, remote);
      return;
    }
    final int revision = remote['revision'] as int;
    if (revision <= entry.revision) {
      return;
    }
    if (entry.dirty && !entry.deleted && _isAnnualDeletion(remote)) {
      // Save before replacing the row, including when a PUT returns the reset directly.
      db.execute('INSERT OR REPLACE INTO annual_copies(scope,id,body) SELECT scope,id,body FROM entries WHERE scope=? AND id=?', [scope, entry.id]);
    }
    if (!entry.dirty || _isAnnualDeletion(remote)) {
      _replace(scope, remote);
      return;
    }
    final bool matches = entry.deleted == remote['deleted'] && (entry.deleted || const DeepCollectionEquality().equals(entry.data, remote['data']));
    if (matches) {
      acknowledge(scope, entry, remote);
    } else {
      db.execute('UPDATE entries SET conflict=? WHERE scope=? AND id=?', [
        jsonEncode(remote),
        scope,
        entry.id,
      ]);
    }
  }

  /// Acknowledge the transmitted generation while preserving subsequent offline edits.
  void acknowledge(String scope, Entry sent, Json remote) {
    if (_isAnnualDeletion(remote)) {
      // The server may already have cleared this entry while the offline deletion was in flight.
      receive(scope, remote);
      return;
    }
    // A preparation can change automatic visibility on the server. Adopt the response
    // only for the acknowledged generation, never over a more recent offline draft.
    final Object? accepted = remote['data'];
    final bool visibilityChanged = accepted is Json && accepted['hiddenByAbsence'] != sent.data['hiddenByAbsence'];
    db.execute(
      '''UPDATE entries SET revision=?, dirty=CASE WHEN generation=? THEN 0 ELSE 1 END,
      body=CASE WHEN generation=? THEN coalesce(?,body) ELSE body END,
      conflict=NULL WHERE scope=? AND id=?''',
      [remote['revision'], sent.generation, sent.generation, if (visibilityChanged) jsonEncode(accepted) else null, scope, sent.id],
    );
  }

  /// The server's annual deletion permanently replaces the expired entry and its contents.
  static bool _isAnnualDeletion(Json remote) => remote['deleted'] == true && remote['data'] is Json && (remote['data'] as Json)['annualReset'] == true;

  /// Choose a local or remote version after verifying the conflict is still current.
  void resolve(String scope, Entry entry, {required bool useLocal}) {
    final Json? remote = entry.conflict;
    if (remote == null) {
      return;
    }
    final Entry? current = get(scope, entry.id);
    if (current?.generation != entry.generation || current?.conflict?['revision'] != remote['revision']) {
      throw StateError(
        translations.notebook.entryChangedCompare,
      );
    }
    if (useLocal) {
      db.execute(
        'UPDATE entries SET revision=?, conflict=NULL WHERE scope=? AND id=?',
        [remote['revision'], scope, entry.id],
      );
    } else {
      _replace(scope, remote);
    }
  }
}

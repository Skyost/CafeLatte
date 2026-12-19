import 'dart:convert';
import 'dart:typed_data';

import 'package:cafe_latte/core/network/api_exception.dart';
import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/journal/data/journal_conflict.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:http/http.dart' as http;

/// Authenticated requests and synchronization between the notebook and its instance.
class AgendaApi {
  /// Creates an API using [client].
  AgendaApi({required this.client});

  /// HTTP client used for requests in this API session.
  final http.Client client;

  /// Send an API request without following redirects and decode its JSON result.
  Future<Json> call(
    String origin,
    String path, {
    String method = 'GET',
    Json? body,
    String? token,
  }) async {
    final http.Request request = http.Request(method, Uri.parse('$origin/api/$path'))
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    final http.Response response = await client.send(request).then(http.Response.fromStream).timeout(Duration(seconds: path == 'integrations/teacher' ? 45 : 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      try {
        final dynamic body = jsonDecode(utf8.decode(response.bodyBytes));
        final dynamic detail = body is Map ? body['data'] : null;
        if (detail is Map && detail['message'] is String) {
          throw ApiException(
            status: response.statusCode,
            message: detail['message'] as String,
            accountDeleted: response.statusCode == 410 && detail['code'] == 'account_deleted',
            reconnectPortal: detail['code'] == 'teacher_login_required' ? detail['portal'] as String? : null,
          );
        }
      } on FormatException {
        // A reverse proxy may return HTML when the notebook server stops.
      }
      throw ApiException(
        status: response.statusCode,
        message: switch (response.statusCode) {
          401 => translations.notebook.sessionExpired,
          502 || 503 || 504 => translations.notebook.serverUnreachable,
          429 => translations.notebook.tooManyAttempts,
          409 => translations.notebook.changedElsewhere,
          _ => translations.notebook.serverStatus(statusCode: response.statusCode),
        },
      );
    }
    if (response.bodyBytes.isEmpty) {
      return {};
    }
    try {
      final dynamic body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Json) {
        return body;
      }
    } on FormatException {
      // Use the same explanation for incomplete JSON and unexpected response types.
    }
    throw ApiException(
      status: response.statusCode,
      message: translations.notebook.unreadableResponse,
    );
  }

  /// Requests a code, opening the instance's challenge only when required. Returns false on cancellation.
  Future<bool> requestCode(String origin, String email, {required Future<String?> Function() challenge}) async {
    Future<Json> send([String? token]) => call(origin, 'auth/request', method: 'POST', body: {'email': email, 'challengeToken': ?token});
    try {
      await send();
    } on ApiException catch (error) {
      if (error.status != 428) {
        rethrow;
      }
      final String? token = await challenge();
      if (token == null) {
        return false;
      }
      await send(token);
    }
    return true;
  }

  /// Exchange the code for a mobile bearer session.
  Future<Session> verify(String origin, String email, String code) async {
    final Json data = await call(
      origin,
      'auth/verify',
      method: 'POST',
      body: {
        'email': email,
        'code': code,
        'client': 'mobile',
      },
    );
    return Session(origin: origin, email: data['email'] as String, token: data['token'] as String, accountId: data['accountId'] as String?);
  }

  /// Apply incremental server pages until the device reaches the newest cursor.
  Future<void> pull(AgendaStore store, Session session) async {
    while (true) {
      final int after = store.position(session.scope);
      final Json page = await call(
        session.origin,
        'items?after=$after',
        token: session.token,
      );
      if (page['accountId'] case final String id when store.accountId(session.scope) == null) {
        store.bindAccount(session.scope, id);
      }
      store.receivePage(session.scope, page, after);
      if (page['more'] != true) {
        return;
      }
    }
  }

  /// Refresh journal state, pull resulting edits and return unresolved conflicts.
  Future<({List<JournalConflict> conflicts, String? version})> syncJournal(
    AgendaStore store,
    Session session,
  ) async {
    final Json result = await call(
      session.origin,
      'integrations/journal/sync',
      method: 'POST',
      token: session.token,
      body: {},
    );
    if (result['status'] == 'disabled') {
      return (conflicts: const <JournalConflict>[], version: null);
    }
    if (result['status'] != 'ready') {
      throw FormatException(translations.notebook.unknownPronoteState);
    }
    await pull(store, session);
    if (result['conflicts'] == 0) {
      return (conflicts: const <JournalConflict>[], version: null);
    }
    final Json issues = await call(
      session.origin,
      'integrations/journal/conflicts',
      token: session.token,
    );
    return (
      conflicts: [
        for (final item in issues['conflicts'] as List) JournalConflict.fromJson(item as Json),
      ],
      version: issues['version'] as String?,
    );
  }

  /// Resolve only the disputed sections from one server snapshot, without publishing any lesson.
  Future<void> chooseAllJournals(Session session, String version, {required bool useRemote}) async {
    await call(
      session.origin,
      'integrations/journal/resolve-all',
      method: 'POST',
      token: session.token,
      body: {'version': version, 'choice': useRemote ? 'remote' : 'local'},
    );
  }

  /// Submit the teacher's choice against the two versions shown by the conflict dialog.
  Future<void> chooseJournal(
    Session session,
    JournalConflict conflict, {
    required bool useRemote,
  }) async {
    await call(
      session.origin,
      'integrations/journal/resolve',
      method: 'POST',
      token: session.token,
      body: {
        'itemId': conflict.itemId,
        'revision': conflict.revision,
        'remoteVersion': conflict.remoteVersion,
        'choice': useRemote ? 'remote' : 'local',
      },
    );
  }

  /// Publish queued local items and documents while preserving edits made during transfer.
  Future<void> sync(AgendaStore store, Session session) async {
    final String scope = session.scope;
    await pull(store, session);
    final List<String> rejected = [];
    for (final Entry entry in store.uploads(scope)) {
      try {
        final List<dynamic> documents = [
          ...?entry.data['attachments'] as List?,
          for (final b in [
            ...?entry.data['additionalContents'] as List?,
            ...?entry.data['assignments'] as List?,
          ])
            ...?b['attachments'] as List?,
        ];
        for (final Map<dynamic, dynamic> a in (entry.deleted ? <dynamic>[] : documents).whereType<Map<dynamic, dynamic>>()) {
          final dynamic id = a['fileId'];
          if (id is! String) {
            continue;
          }
          final Uint8List? bytes = store.fileBytes(scope, id, pendingOnly: true);
          if (bytes == null) {
            continue;
          }
          final Json saved = await call(
            session.origin,
            'files',
            method: 'POST',
            token: session.token,
            body: {
              'bytes': base64Encode(bytes),
            },
          );
          if (saved['id'] != id) {
            throw FormatException(
              translations.notebook.incompleteTransfer,
            );
          }
        }
        final Json response = await call(
          session.origin,
          'items/${entry.id}',
          method: 'PUT',
          token: session.token,
          body: {
            'baseRevision': entry.revision,
            'deleted': entry.deleted,
            'data': entry.data,
          },
        );
        store.acknowledge(scope, entry, response['item'] as Json);
        if (entry.deleted) {
          continue;
        }
        for (final a in documents) {
          if (a['fileId'] is String) {
            store.db.execute(
              'UPDATE lesson_files SET sent=1 WHERE scope=? AND id=?',
              [scope, a['fileId']],
            );
          }
        }
      } on ApiException catch (error) {
        if (error.status == 400 || error.status == 413) {
          rejected.add(entry.title);
        } else if (error.status == 409) {
          await pull(store, session);
        } else {
          rethrow;
        }
      }
    }
    if (rejected.isNotEmpty) {
      throw ApiException(
        status: 400,
        message: translations.notebook.rejectedEntries(rejected: rejected.join(', ')),
      );
    }
  }
}

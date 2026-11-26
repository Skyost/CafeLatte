import 'package:cafe_latte/core/utils/json.dart';

/// Two versions of a lesson whose divergence requires a teacher's decision.
class JournalConflict {
  /// Creates a conflict between the two versions of a lesson.
  const JournalConflict({
    required this.itemId,
    required this.revision,
    required this.remoteVersion,
    required this.local,
    required this.remote,
  });

  /// Decode the version identifiers and snapshots returned by the instance.
  factory JournalConflict.fromJson(Json row) => JournalConflict(
    itemId: row['itemId'] as String,
    revision: row['revision'] as int,
    remoteVersion: row['remoteVersion'] as String,
    local: row['local'] as Json,
    remote: row['remote'] as Json,
  );

  /// Lesson whose two versions differ.
  final String itemId;

  /// PRONOTE observation the choice answers, so that an obsolete resolution is rejected.
  final String remoteVersion;

  /// Local notebook revision observed when the conflict was fetched.
  final int revision;

  /// Version kept by Café Latte, shown for the teacher's decision.
  final Json local;

  /// Version read from PRONOTE, shown for the teacher's decision.
  final Json remote;
}

import 'dart:async';

import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:cafe_latte/features/board/domain/lesson_homework.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/features/notebook/data/lesson_parts.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

/// The timetable entry shown by a lesson module and work due at this occurrence.
typedef BoardLessonSelection = ({Entry entry, bool current, List<Assignment> expected});

/// Both board views share one journal read while displaying the same lesson.
final FutureProviderFamily<void, (Session, String)> _journal = FutureProvider.autoDispose.family<void, (Session, String)>((ref, selection) async {
  await ref.read(workspaceProvider).readLesson(selection.$1, selection.$2);
}, retry: (count, error) => null);

/// Follow notebook changes and the next timetable boundary without querying the notebook on every clock tick.
final Provider<BoardLessonSelection?> boardLessonProvider = Provider.autoDispose<BoardLessonSelection?>((ref) {
  final Workspace workspace = ref.watch(workspaceProvider);
  final DateTime now = clock.now();
  final List<Entry> entries = workspace.entries;
  final ({Entry entry, bool current})? lesson = lessonOfDay(entries, now);
  final Entry? entry = lesson?.entry;
  final Session? session = workspace.session;
  if (entry != null && !entry.dirty && entry.conflict == null && entry.data['schoolId'] is String && session != null && !session.local) {
    ref.watch(_journal((session, entry.id)));
  }
  final DateTime boundary;
  if (lesson == null) {
    boundary = DateTime(now.year, now.month, now.day + 1);
  } else if (lesson.current) {
    boundary = DateTime.tryParse(lesson.entry.data['end'] as String? ?? '') ?? lesson.entry.start!.add(const Duration(hours: 1));
  } else {
    boundary = lesson.entry.start!;
  }
  final timer = Timer(boundary.difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return lesson == null ? null : (entry: lesson.entry, current: lesson.current, expected: homeworkForLesson(lesson.entry, entries));
});

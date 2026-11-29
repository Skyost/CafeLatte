import 'dart:math';

import 'package:cafe_latte/features/board/domain/board_modules.dart';

/// Entries already drawn and entries still available in this round.
typedef DrawRound = ({List<String> selected, List<String> remaining});

/// Ignores blank lines and case-insensitive duplicates, retaining the spelling in the current roster.
DrawRound drawRound(String roster, List<String> drawn) {
  final Map<String, String> entries = rosterEntries(roster);
  final selected = <String>[];
  for (final previous in drawn) {
    final String? label = entries.remove(previous.toLowerCase());
    if (label != null) {
      selected.add(label);
    }
  }
  return (selected: selected, remaining: entries.values.toList());
}

/// Picks uniformly from the remaining entries. Restarting a round is explicit.
List<String> drawNext(DrawRound round) => [
  ...round.selected,
  if (round.remaining.isNotEmpty) round.remaining[Random().nextInt(round.remaining.length)],
];

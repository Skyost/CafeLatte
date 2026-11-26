import 'package:checks/context.dart';
import 'package:flutter_test/flutter_test.dart' show Finder;

/// Checks on the widgets matched by a finder, as `findsOneWidget` and its siblings do with matchers.
extension FinderChecks on Subject<Finder> {
  /// Expects exactly one matching widget.
  void findsOne() => findsExactly(1);

  /// Expects no matching widget.
  void findsNothing() => findsExactly(0);

  /// Expects exactly [count] matching widgets.
  void findsExactly(int count) => context.expect(
    () => ['finds $count widget${count == 1 ? '' : 's'}'],
    (finder) {
      final int found = finder.evaluate().length;
      return found == count ? null : Rejection(actual: [finder.toString()], which: ['found $found']);
    },
  );
}

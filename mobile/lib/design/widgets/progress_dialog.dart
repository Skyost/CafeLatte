import 'dart:async';

import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Runs [task] behind a waiting dialog that names what is happening, then returns its result or rethrows its error.
///
/// The dialog only appears when the task lasts longer than [delay], so quick actions do not flash. It cannot be
/// dismissed, which keeps the user from starting the same action twice. Only wrap work that shows no interface of its
/// own, such as a request or a computation: pickers and dialogs opened by [task] would sit under the waiting dialog.
Future<T> runWithProgress<T>(
  BuildContext context, {
  required String label,
  required Future<T> Function() task,
  Duration delay = const Duration(milliseconds: 250),
}) async {
  final NavigatorState navigator = Navigator.of(context, rootNavigator: true);
  final _ProgressRoute route = _ProgressRoute(label: label);
  final Timer timer = Timer(delay, () {
    if (navigator.mounted) {
      navigator.push(route).ignore();
    }
  });
  try {
    return await task();
  } finally {
    timer.cancel();
    if (route.isActive) {
      navigator.removeRoute(route);
    }
  }
}

/// A modal route that holds the waiting card above a dimmed page.
class _ProgressRoute extends PageRouteBuilder<void> {
  _ProgressRoute({required String label})
    : super(
        opaque: false,
        barrierDismissible: false,
        transitionDuration: const Duration(milliseconds: 160),
        reverseTransitionDuration: const Duration(milliseconds: 120),
        pageBuilder: (context, animation, secondaryAnimation) => _ProgressCard(label: label),
        transitionsBuilder: (context, animation, secondaryAnimation, child) => FadeTransition(opacity: animation, child: child),
      );

  @override
  Color? get barrierColor => null;
}

/// The waiting card: a spinner beside the name of the running action.
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.label});

  /// What the user is waiting for.
  final String label;

  @override
  Widget build(BuildContext context) {
    final LattePalette palette = context.palette;
    // The back button must not close the dialog while the task runs.
    return PopScope(
      canPop: false,
      child: ColoredBox(
        color: palette.shadow.withValues(alpha: 0.28),
        child: Center(
          child: Semantics(
            liveRegion: true,
            label: label,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 40),
              padding: const EdgeInsets.fromLTRB(LatteSpace.xl, LatteSpace.xl, LatteSpace.xxl, LatteSpace.xl),
              decoration: BoxDecoration(
                color: palette.page,
                border: Border.all(color: palette.line),
                borderRadius: BorderRadius.circular(LatteRadius.xl),
                boxShadow: [BoxShadow(color: palette.shadow.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 8))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: LatteSpace.md,
                children: [
                  const FCircularProgress(),
                  Flexible(
                    child: ExcludeSemantics(
                      child: Text(
                        label,
                        style: TextStyle(color: palette.ink, fontWeight: LatteWeight.semibold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

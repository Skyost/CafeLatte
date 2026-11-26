import 'dart:async';

import 'package:cafe_latte/core/utils/background.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/foundation.dart';
import 'package:sentry/sentry.dart';

/// The mobile distribution chooses its own public DSN, independently of the notebook server.
const _dsn = String.fromEnvironment('CAFELATTE_SENTRY_DSN');

/// Only a public DSN can activate diagnostics or be named in the mobile privacy notice.
final Uri? diagnosticsEndpoint = () {
  final Uri? uri = Uri.tryParse(_dsn.trim());
  if (uri == null ||
      !{'https', 'http'}.contains(uri.scheme) ||
      uri.host.isEmpty ||
      !RegExp(r'^\w+$').hasMatch(uri.userInfo) ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.pathSegments.isEmpty ||
      !RegExp(r'^\d+$').hasMatch(uri.pathSegments.last)) {
    return null;
  }
  return uri;
}();

/// Disclosure available offline, including when using a device-only notebook.
String get diagnosticsNotice => diagnosticsEndpoint == null ? translations.core.diagnosticsDisabled : translations.core.diagnosticsEnabled(host: diagnosticsEndpoint!.host);

/// The Dart SDK handles unhandled isolate errors. Flutter also reports framework errors to its own handler.
Future<void> initializeDiagnostics() async {
  if (diagnosticsEndpoint == null) {
    return;
  }
  await Sentry.init((options) {
    options
      ..dsn = _dsn.trim()
      ..debug = false
      ..maxBreadcrumbs = 0
      ..enablePrintBreadcrumbs = false
      ..sendDefaultPii = false
      ..sendClientReports = false
      ..beforeSend = diagnosticEvent;
    options.tracePropagationTargets.clear();
  });
  final FlutterExceptionHandler? previous = FlutterError.onError;
  FlutterError.onError = (details) {
    previous?.call(details);
    if (!details.silent) {
      runInBackground(
        () async {
          await Sentry.captureException(details.exception, stackTrace: details.stack);
        },
        name: 'diagnostics',
      );
    }
  };
}

/// Rebuild an exception from code locations only. Raw error messages can contain input or lesson content.
SentryEvent? diagnosticEvent(SentryEvent event, Hint hint) {
  final List<SentryException>? exceptions = event.exceptions;
  if (exceptions == null || exceptions.isEmpty) {
    return null;
  }
  hint.attachments.clear();
  hint.screenshot = null;
  hint.viewHierarchy = null;
  return SentryEvent(
    eventId: event.eventId,
    timestamp: event.timestamp,
    level: SentryLevel.error,
    platform: 'dart',
    tags: const {'component': 'mobile'},
    exceptions: [
      for (final error in exceptions)
        SentryException(
          type: _codeName(error.type) ?? 'Error',
          value: 'Erreur de l’application mobile',
          stackTrace: SentryStackTrace(
            frames: [
              for (final frame in error.stackTrace?.frames ?? <SentryStackFrame>[])
                SentryStackFrame(
                  fileName: _dartFile(frame.fileName ?? frame.absPath),
                  function: _codeName(frame.function),
                  lineNo: frame.lineNo,
                  colNo: frame.colNo,
                ),
            ],
          ),
        ),
    ],
  );
}

String? _codeName(String? name) => name != null && RegExp(r'^[\w.$<>]{1,120}$').hasMatch(name) ? name : null;

String? _dartFile(String? path) {
  final String? file = path?.split(RegExp(r'[?#]')).first.split('/').last;
  return file != null && RegExp(r'^[\w.-]+\.dart$').hasMatch(file) ? file : null;
}

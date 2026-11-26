import 'dart:convert';

import 'package:cafe_latte/core/diagnostics/diagnostics.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry/sentry.dart';

void main() {
  test('le rapport garde le code et retire les données du carnet', () {
    const secret = 'private-fixture';
    final hint = Hint.withAttachment(SentryAttachment.fromIntList([1], secret));
    final SentryEvent? report = diagnosticEvent(
      SentryEvent(
        message: SentryMessage(secret),
        breadcrumbs: [Breadcrumb(message: secret)],
        user: SentryUser(email: secret),
        exceptions: [
          SentryException(
            type: 'StateError',
            value: secret,
            stackTrace: SentryStackTrace(
              frames: [
                SentryStackFrame(
                  fileName: '/home/$secret/editor.dart?token=$secret',
                  function: 'save',
                  lineNo: 14,
                  vars: {'token': secret},
                ),
              ],
            ),
          ),
        ],
      ),
      hint,
    );
    check(jsonEncode(report!.toJson())).not(Condition.it<String>()..contains(secret));
    check(report.exceptions!.single.stackTrace!.frames.single.fileName).equals('editor.dart');
    check(hint.attachments).isEmpty;
    check(diagnosticEvent(SentryEvent(message: SentryMessage(secret)), Hint())).isNull;
  });
}

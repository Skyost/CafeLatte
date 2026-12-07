import 'dart:convert';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/i18n/strings.g.dart';

/// Connection details for one hosted notebook or the device-only notebook.
class Session {
  /// Restore an authenticated session for an instance.
  const Session({required this.origin, required this.email, required this.token, this.accountId});

  /// Open the device-only notebook without credentials.
  const Session.local() : origin = '', email = '', token = '', accountId = null;

  /// Whether this notebook can be used without contacting an instance.
  bool get local => origin.isEmpty;

  /// Partition key for locally cached items belonging to this instance and account.
  String get scope => local ? 'local' : jsonEncode([origin, email.toLowerCase()]);

  /// Address of the notebook server, empty for the device-only notebook.
  final String origin;

  /// Account the session belongs to.
  final String email;

  /// Bearer credential issued to this device.
  final String token;

  /// Server identity distinguishes two registrations using the same address.
  final String? accountId;

  /// Serialize this session for the device's credential store.
  Json toJson() => {'origin': origin, 'email': email, 'token': token, if (accountId != null) 'accountId': accountId};

  /// Restore a session previously written by the mobile client.
  factory Session.fromJson(Json data) => Session(origin: data['origin'] as String, email: data['email'] as String, token: data['token'] as String, accountId: data['accountId'] as String?);
}

/// Default sign-in destination for this build, also used by the settings reset.
String get defaultInstance {
  const configured = String.fromEnvironment('CAFELATTE_INSTANCE');
  return configured.trim().isEmpty ? 'https://carnet.cafe-latte.fr' : configured.trim();
}

/// Validate an explicit HTTP or HTTPS notebook origin, including an optional port.
String normalizeOrigin(String value) {
  final Uri? uri = Uri.tryParse(value.trim());
  if (uri == null || uri.host.isEmpty || !(uri.isScheme('https') || uri.isScheme('http')) || uri.userInfo.isNotEmpty || !{'', '/'}.contains(uri.path) || uri.hasQuery || uri.hasFragment) {
    throw FormatException(
      translations.notebook.invalidOrigin,
    );
  }
  return uri.origin;
}

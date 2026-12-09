import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:file_picker/file_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';

/// Reads the account QR code of a PRONOTE teacher space, keeping only its HTTPS data.
Json parseTeacherQr(String text) {
  if (text.length > 12000) {
    throw FormatException(translations.school.qrTooLarge);
  }
  Object? raw;
  try {
    raw = jsonDecode(text);
  } on FormatException {
    /* Show a consistent scanner message. */
  }
  if (raw is! Map ||
      raw['url'] is! String ||
      !['jeton', 'login'].every(
        (k) => raw is Map && raw[k] is String && (raw[k] as String).isNotEmpty && (raw[k] as String).length <= 4096,
      )) {
    throw FormatException(
      translations.school.chooseQr,
    );
  }
  final Uri? uri = Uri.tryParse(raw['url'] as String);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      (uri.hasPort && uri.port != 443) ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      !RegExp(r'^/(?:[\w-]+/)*(?:mobile\.)?professeur\.html$').hasMatch(uri.path)) {
    throw FormatException(translations.school.teacherQrRequired);
  }
  return {'url': uri.toString(), 'login': raw['login'], 'jeton': raw['jeton']};
}

/// Reads a teacher QR code from an image chosen by the user, or null when none is chosen.
Future<Json?> readQrFile() async {
  final List<PlatformFile> pick = await FilePicker.pickFiles(type: FileType.image);
  final PlatformFile? file = pick.firstOrNull;
  if (file == null) {
    return null;
  }
  const int maxSize = 12 * 1024 * 1024;
  if ((await file.length() ?? 0) > maxSize) {
    throw FormatException(translations.school.imageTooLarge);
  }
  final controller = MobileScannerController(autoStart: false);
  Directory? temporary;
  try {
    String? path = file.path;
    if (path == null) {
      temporary = await (await getTemporaryDirectory()).createTemp('qr-');
      final File copy = File('${temporary.path}/qr');
      final IOSink sink = copy.openWrite();
      int size = 0;
      try {
        await for (final Uint8List chunk in file.readAsByteStream()) {
          size += chunk.length;
          if (size > maxSize) {
            throw FormatException(translations.school.imageTooLargeShort);
          }
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      path = copy.path;
    }
    final BarcodeCapture? found = await controller.analyzeImage(
      path,
      formats: [BarcodeFormat.qrCode],
    );
    final String? data = found?.barcodes.firstOrNull?.rawValue;
    if (data == null) {
      throw FormatException(translations.school.noReadableQr);
    }
    return parseTeacherQr(data);
  } finally {
    await controller.dispose();
    await temporary?.delete(recursive: true);
  }
}

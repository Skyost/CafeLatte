import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/school/data/teacher_qr.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Camera scanner of the teacher account QR code.
class TeacherQrScanner extends StatefulWidget {
  /// Creates the scanner.
  const TeacherQrScanner({super.key});
  @override
  State<TeacherQrScanner> createState() => _TeacherQrScannerState();
}

class _TeacherQrScannerState extends State<TeacherQrScanner> {
  final scan = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  String error = '';
  bool done = false;
  @override
  void dispose() {
    scan.dispose();
    super.dispose();
  }

  void detected(BarcodeCapture capture) {
    if (done || !mounted) {
      return;
    }
    final String? raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null) {
      return;
    }
    try {
      final Json qr = parseTeacherQr(raw);
      done = true;
      Navigator.pop(context, qr);
    } on FormatException catch (e) {
      if (error != e.message) {
        setState(() => error = e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) => FScaffold(
    childPad: false,
    header: FHeader.nested(
      title: Text(translations.common.scanQr),
      prefixes: [
        FHeaderAction.back(
          semanticsLabel: translations.common.back,
          onPress: () => Navigator.maybePop(context),
        ),
      ],
    ),
    child: Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: scan,
                onDetect: detected,
                errorBuilder: (_, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      translations.school.cameraPermission,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.palette.cream),
                    ),
                  ),
                ),
              ),
              // A frame shows where to place the code.
              Center(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    border: Border.all(color: context.palette.caramel, width: 3),
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: error.isEmpty
              ? Text(
                  translations.school.frameQr,
                  textAlign: TextAlign.center,
                )
              : FAlert(
                  variant: FAlertVariant.destructive,
                  icon: const Icon(FLucideIcons.triangleAlert),
                  title: Text(error),
                ),
        ),
      ],
    ),
  );
}

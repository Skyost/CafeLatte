import 'package:cafe_latte/core/utils/text.dart';
import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/bookmark.dart';
import 'package:cafe_latte/design/widgets/latte_brand.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/settings/presentation/settings_page.dart';
import 'package:cafe_latte/features/sign_in/presentation/login_page.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// The first screen without a notebook: sign in to a server or keep the notebook on this device.
class WelcomePage extends ConsumerStatefulWidget {
  /// Creates the welcome screen.
  const WelcomePage({super.key});

  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  /// Why the device-only notebook could not be opened.
  String? error;

  /// Open the sign-in form above this screen.
  Future<void> signIn() => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const LoginPage()),
  );

  /// Open the notebook stored on this device only.
  Future<void> openLocal() async {
    setState(() => error = null);
    try {
      await ref.read(workspaceProvider).open(const Session.local());
    } catch (_) {
      if (mounted) {
        setState(() => error = translations.signIn.localFailed);
      }
    }
  }

  @override
  Widget build(BuildContext context) => FScaffold(
    child: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(6, 16, 6, 20),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 480,
                minHeight: constraints.maxHeight - 36,
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // The cover takes the free height so the choices sit within reach of the thumb.
                    const Expanded(child: _Cover()),
                    const SizedBox(height: 32),
                    Text(
                      translations.signIn.chooseStorage,
                      style: display.copyWith(fontSize: 30, letterSpacing: -0.6),
                    ),
                    const SizedBox(height: 18),
                    if (ref.watch(workspaceProvider).notice case final String notice) ...[
                      FAlert(title: Text(notice)),
                      const SizedBox(height: 12),
                    ],
                    _Choice(
                      icon: FLucideIcons.cloud,
                      title: translations.signIn.online,
                      description: translations.signIn.onlineHint,
                      primary: true,
                      onPress: signIn,
                    ),
                    const SizedBox(height: 10),
                    _Choice(
                      icon: FLucideIcons.smartphone,
                      title: translations.signIn.useOffline,
                      description: translations.signIn.offlineHint,
                      onPress: openLocal,
                    ),
                    const SizedBox(height: 8),
                    FButton(
                      variant: .ghost,
                      prefix: const Icon(FLucideIcons.settings),
                      onPress: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SettingsPage())),
                      child: Text(translations.settings.title),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 14),
                      FAlert(
                        variant: FAlertVariant.destructive,
                        icon: const Icon(FLucideIcons.triangleAlert),
                        title: Text(error!),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The notebook cover of the web sign-in page: the signature above today's date, marked by the caramel ribbon.
class _Cover extends StatelessWidget {
  const _Cover();

  @override
  Widget build(BuildContext context) {
    final DateTime today = clock.now();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.chrome,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          const Positioned(
            top: 0,
            right: 28,
            child: ExcludeSemantics(child: Bookmark(width: 18, height: 64)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LatteBrand(width: 190, inverse: true),
                const SizedBox(height: 56),
                const Spacer(),
                Text(
                  capitalized(DateFormat('EEEE', 'fr_FR').format(today)),
                  style: TextStyle(color: context.palette.onChromeMuted),
                ),
                Text(
                  DateFormat('d MMMM', 'fr_FR').format(today),
                  style: display.copyWith(
                    fontSize: 44,
                    color: context.palette.onChromeStrong,
                    letterSpacing: -1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One way to open the notebook, as a large card that names where the notes will live.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.description,
    required this.onPress,
    this.primary = false,
  });

  /// Pictogram of the storage place.
  final IconData icon;

  /// Name of the action.
  final String title;

  /// Where the notes are kept with this choice.
  final String description;

  /// Called when the card is pressed.
  final VoidCallback onPress;

  /// Whether this is the recommended choice, drawn on a roasted surface.
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final LattePalette palette = context.palette;
    final Color foreground = primary ? palette.onChromeStrong : palette.ink;
    return FTappable(
      onPress: onPress,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: primary ? palette.chromeRaised : palette.page,
          border: primary ? null : Border.all(color: palette.line),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
          child: Row(
            spacing: 14,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: primary ? const Color(0x24fffdfa) : palette.foam,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(icon, size: 20, color: primary ? palette.onChromeStrong : palette.crema),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      description,
                      style: TextStyle(
                        color: primary ? palette.onChromeMuted : palette.muted,
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(FLucideIcons.chevronRight, size: 20, color: primary ? palette.onChromeStrong : palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}

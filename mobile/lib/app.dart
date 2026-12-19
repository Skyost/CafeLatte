import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/latte_frame.dart';
import 'package:cafe_latte/design/widgets/popover_back.dart';
import 'package:cafe_latte/features/appearance/domain/theme_preference.dart';
import 'package:cafe_latte/features/home/presentation/home_page.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/features/sign_in/presentation/welcome_page.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

/// The application root, which opens the sign-in screen or the notebook once local storage is ready.
class LatteApp extends ConsumerStatefulWidget {
  /// Creates the application root.
  const LatteApp({super.key});
  @override
  ConsumerState<LatteApp> createState() => _LatteAppState();
}

class _LatteAppState extends ConsumerState<LatteApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(workspaceProvider).initialize());
  }

  @override
  Widget build(BuildContext context) {
    final Workspace workspace = ref.watch(workspaceProvider);
    return PopoverBack(
      child: MaterialApp(
        onNavigationNotification: PopoverBack.keepBack,
        title: translations.common.appName,
        debugShowCheckedModeBanner: false,
        locale: const Locale('fr', 'FR'),
        localizationsDelegates: const [
          ...FLocalizations.localizationsDelegates,
          FlutterQuillLocalizations.delegate,
        ],
        supportedLocales: FLocalizations.supportedLocales,
        // The rich-text editor and pull-to-refresh indicator share the notebook colors.
        theme: _materialTheme(LattePalette.light),
        darkTheme: _materialTheme(LattePalette.dark),
        themeMode: ref.watch(themePreferenceProvider).mode,
        builder: (context, child) => LatteFrame(child: child),
        home: workspace.ready
            ? (workspace.session == null ? const WelcomePage() : const AgendaHome())
            : FScaffold(
                child: Center(
                  child: workspace.initError == null
                      ? const FCircularProgress()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              workspace.initError!,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: LatteSpace.md),
                            FButton(
                              mainAxisSize: MainAxisSize.min,
                              onPress: workspace.initialize,
                              child: Text(translations.common.retry),
                            ),
                          ],
                        ),
                ),
              ),
      ),
    );
  }
}

/// Material theme of [palette], shared by the rich-text editor and pull-to-refresh indicator.
ThemeData _materialTheme(LattePalette palette) => ThemeData(
  useMaterial3: true,
  brightness: palette.brightness,
  fontFamily: sans,
  colorScheme: ColorScheme.fromSeed(
    seedColor: palette.espresso,
    brightness: palette.brightness,
    primary: palette.espresso,
    onPrimary: palette.page,
    surface: palette.page,
    onSurface: palette.ink,
  ),
  scaffoldBackgroundColor: palette.paper,
);

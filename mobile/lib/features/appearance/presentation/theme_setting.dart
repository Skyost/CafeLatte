import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/design/widgets/segmented.dart';
import 'package:cafe_latte/features/appearance/domain/theme_preference.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Chooses between the light, dark and phone-following themes.
class ThemeSetting extends ConsumerWidget {
  /// Creates the theme preference of the account settings.
  const ThemeSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingPanel(
    title: translations.appearance.title,
    hint: translations.appearance.hint,
    children: [
      Segmented<ThemePreference>(
        label: translations.appearance.title,
        expand: true,
        minimumChoiceWidth: 72,
        values: {
          ThemePreference.system: translations.appearance.system,
          ThemePreference.light: translations.appearance.light,
          ThemePreference.dark: translations.appearance.dark,
        },
        value: ref.watch(themePreferenceProvider),
        onChanged: (preference) => ref.read(themePreferenceProvider.notifier).choose(preference),
      ),
    ],
  );
}

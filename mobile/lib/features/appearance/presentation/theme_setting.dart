import 'package:cafe_latte/design/theme/app_theme.dart';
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
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(translations.appearance.title, style: const TextStyle(fontWeight: LatteWeight.semibold)),
      Text(translations.appearance.hint, style: TextStyle(color: context.palette.muted)),
      const SizedBox(height: LatteSpace.sm),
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

import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

/// Theme chosen on this device.
enum ThemePreference {
  /// Follows the phone's light or dark setting.
  system(ThemeMode.system),

  /// Always uses the daytime palette.
  light(ThemeMode.light),

  /// Always uses the evening palette.
  dark(ThemeMode.dark);

  const ThemePreference(this.mode);

  /// Matching mode of the application.
  final ThemeMode mode;
}

/// Theme chosen on this device, which follows the phone until the notebook storage is open.
final NotifierProvider<ThemePreferenceNotifier, ThemePreference> themePreferenceProvider = NotifierProvider<ThemePreferenceNotifier, ThemePreference>(ThemePreferenceNotifier.new);

/// Reads and remembers the theme chosen on this device.
class ThemePreferenceNotifier extends Notifier<ThemePreference> {
  @override
  ThemePreference build() {
    if (!ref.watch(workspaceProvider.select((w) => w.ready))) {
      return ThemePreference.system;
    }
    final String stored = ref.read(workspaceProvider).store.theme;
    return ThemePreference.values.where((preference) => preference.name == stored).firstOrNull ?? ThemePreference.system;
  }

  /// Remembers [preference] and applies it.
  void choose(ThemePreference preference) {
    ref.read(workspaceProvider).store.setTheme(preference.name);
    state = preference;
  }
}

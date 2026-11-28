import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

part 'palette.g.dart';

/// The café colors of one theme.
///
/// The evening palette swaps milk and roast tones. Chrome surfaces, such as covers and the week strip, stay dark in
/// both themes.
@immutable
class LattePalette {
  const LattePalette._({
    required this.brightness,
    required this.paper,
    required this.page,
    required this.muted,
    required this.line,
    required this.controlBorder,
    required this.espresso,
    required this.roast,
    required this.latte,
    required this.foam,
    required this.caramel,
    required this.crema,
    required this.danger,
    required this.onDanger,
    required this.vacationSurface,
    required this.vacationMark,
    required this.chrome,
    required this.chromeRaised,
    required this.onChrome,
    required this.onChromeStrong,
    required this.onChromeMuted,
    required this.shadow,
  });

  /// Daytime palette, also kept by surfaces shown to a class.
  static const LattePalette light = _lightPalette;

  /// Evening palette.
  static const LattePalette dark = _darkPalette;

  /// Whether this is the daytime or the evening palette.
  final Brightness brightness;

  /// Page background.
  final Color paper;

  /// Card and dialog surface.
  final Color page;

  /// Body text.
  Color get ink => espresso;

  /// Secondary text.
  final Color muted;

  /// Borders and hairlines of cards.
  final Color line;

  /// Borders of buttons and fields, darker than [line] so that controls stand out from cards.
  final Color controlBorder;

  /// Dark roast in daytime, milk in the evening: body text, titles, primary buttons and icons.
  final Color espresso;

  /// Medium roast for secondary structure.
  final Color roast;

  /// Milky tone for raised surfaces.
  final Color latte;

  /// Pale milk tone for secondary and muted surfaces.
  final Color foam;

  /// Caramel accent, used for the bookmark of the chosen day.
  final Color caramel;

  /// Crema accent, used for service headings.
  final Color crema;

  /// Destructive actions and errors.
  final Color danger;

  /// Text on [danger].
  final Color onDanger;

  /// Background for dates during school vacations.
  final Color vacationSurface;

  /// Foreground for the school vacation label.
  final Color vacationMark;

  /// Roasted surface that stays dark in both themes: covers, the week strip and featured cards.
  final Color chrome;

  /// Raised element on [chrome].
  final Color chromeRaised;

  /// Text on [chrome].
  final Color onChrome;

  /// Emphasized text on [chrome].
  final Color onChromeStrong;

  /// Secondary text on [chrome].
  final Color onChromeMuted;

  /// Base of shadows and overlays, which darken in both themes.
  final Color shadow;

  /// ForUI colors of this palette.
  FColors get colors => FColors(
    brightness: brightness,
    systemOverlayStyle: brightness == Brightness.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
    barrier: shadow.withValues(alpha: 0.33),
    background: paper,
    foreground: ink,
    primary: espresso,
    primaryForeground: page,
    secondary: foam,
    secondaryForeground: espresso,
    muted: foam,
    mutedForeground: muted,
    destructive: danger,
    destructiveForeground: onDanger,
    error: danger,
    errorForeground: onDanger,
    card: page,
    // ForUI draws buttons, fields and tiles with this color; cards keep the lighter [line].
    border: controlBorder,
  );

  /// ForUI theme of this palette.
  FThemeData get theme {
    final FColors colors = this.colors;
    return FThemeData(
      colors: colors,
      touch: true,
      typography: FTypography(
        display: FTypeface.inherit(colors: colors, touch: true, fontFamily: serif),
        body: FTypeface.inherit(colors: colors, touch: true, fontFamily: sans),
      ),
    );
  }
}

/// Gives access to the palette of the current theme.
extension LattePaletteContext on BuildContext {
  /// Palette matching the brightness of the enclosing ForUI theme.
  LattePalette get palette => theme.colors.brightness == Brightness.dark ? LattePalette.dark : LattePalette.light;
}

/// Green of the class screen, which imitates a real chalkboard whatever the notebook palette.
const chalkboard = Color(0xff203f35);

/// Accent drawn on the chalkboard.
const chalkAccent = Color(0xff7e591e);

/// Serif family for titles.
const serif = 'DM Serif Text';

/// Sans-serif family for body text.
const sans = 'DM Sans';

/// Base style of serif titles, which take the color of the surrounding text unless given one.
const display = TextStyle(
  fontFamily: serif,
  height: 1.12,
  letterSpacing: -0.3,
);

/// Header actions at the size of the web's icon buttons rather than ForUI's larger default.
final headerStyle = FHeaderStyleDelta.delta(
  actionStyle: .delta(iconStyle: .delta([.all(const .delta(size: 23))])),
);

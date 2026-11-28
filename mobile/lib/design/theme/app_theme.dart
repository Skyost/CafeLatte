import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// The café colors of one theme, after the web interface's tokens (packages/base/app/assets/styles/_base.scss), so
/// both clients read as one product.
///
/// The evening palette swaps milk and roast tones. Chrome surfaces, such as covers and the week strip, stay dark in
/// both themes.
@immutable
class LattePalette {
  const LattePalette._({
    required this.brightness,
    required this.paper,
    required this.cream,
    required this.ink,
    required this.muted,
    required this.edge,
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
    required this.shade,
    required this.chrome,
    required this.chromeRaised,
    required this.onChrome,
    required this.onChromeStrong,
    required this.onChromeMuted,
    required this.shadow,
  });

  /// Daytime palette, also kept by surfaces shown to a class.
  static const light = LattePalette._(
    brightness: Brightness.light,
    paper: Color(0xfffaf6f0),
    cream: Color(0xfffffdfa),
    ink: Color(0xff2b1d16),
    muted: Color(0xff6b5446),
    edge: Color(0xffe6dacb),
    controlBorder: Color(0xffc4b8af),
    espresso: Color(0xff2b1d16),
    roast: Color(0xff64483a),
    latte: Color(0xffe3d1bc),
    foam: Color(0xfff3e9dd),
    caramel: Color(0xffc59248),
    crema: Color(0xffa3612a),
    danger: Color(0xff944a38),
    onDanger: Color(0xfffffdfa),
    vacationSurface: Color(0xffe2ecda),
    vacationMark: Color(0xff516846),
    shade: Color(0xfff1e7db),
    chrome: Color(0xff2b1d16),
    chromeRaised: Color(0xff4a352a),
    onChrome: Color(0xfff3e9dd),
    onChromeStrong: Color(0xfffffdfa),
    onChromeMuted: Color(0xffe3d1bc),
    shadow: Color(0xff2b1d16),
  );

  /// Evening palette.
  static const dark = LattePalette._(
    brightness: Brightness.dark,
    paper: Color(0xff18110d),
    cream: Color(0xff211813),
    ink: Color(0xfff4e8d9),
    muted: Color(0xffbca796),
    edge: Color(0xff3a2b22),
    controlBorder: Color(0xff5a4b40),
    espresso: Color(0xfff4e8d9),
    roast: Color(0xffd3b59b),
    latte: Color(0xff4c392d),
    foam: Color(0xff2f2219),
    caramel: Color(0xffd7a65f),
    crema: Color(0xffe7a974),
    danger: Color(0xffe48d78),
    onDanger: Color(0xff18110d),
    vacationSurface: Color(0xff303d2c),
    vacationMark: Color(0xffb3cda6),
    shade: Color(0xff2a1f18),
    chrome: Color(0xff0f0a07),
    chromeRaised: Color(0xff2a1e17),
    onChrome: Color(0xfff3e9dd),
    onChromeStrong: Color(0xfffffdfa),
    onChromeMuted: Color(0xffe3d1bc),
    shadow: Color(0xff000000),
  );

  /// Whether this is the daytime or the evening palette.
  final Brightness brightness;

  /// Page background.
  final Color paper;

  /// Card and dialog surface.
  final Color cream;

  /// Body text.
  final Color ink;

  /// Secondary text.
  final Color muted;

  /// Borders and hairlines of cards.
  final Color edge;

  /// Borders of buttons and fields, darker than [edge] so that controls stand out from cards.
  final Color controlBorder;

  /// Dark roast in daytime, milk in the evening: titles, primary buttons and icons.
  final Color espresso;

  /// Medium roast for secondary structure.
  final Color roast;

  /// Milky tone for raised surfaces.
  final Color latte;

  /// Pale milk tone for secondary surfaces.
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

  /// Tracks and muted backgrounds.
  final Color shade;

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
    primaryForeground: cream,
    secondary: foam,
    secondaryForeground: espresso,
    muted: shade,
    mutedForeground: muted,
    destructive: danger,
    destructiveForeground: onDanger,
    error: danger,
    errorForeground: onDanger,
    card: cream,
    // ForUI draws buttons, fields and tiles with this color; cards keep the lighter [edge].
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

// The class screen imitates a real green chalkboard, whatever the notebook palette.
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

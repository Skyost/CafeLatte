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
    required this.slate,
    required this.chrome,
    required this.chromeRaised,
    required this.onChrome,
    required this.onChromeStrong,
    required this.onChromeMuted,
    required this.onChromeAccent,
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

  /// Blue-grey of the voice level module, readable on [page].
  final Color slate;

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

  /// Caramel softened with milk, for icons and marks on [chrome].
  final Color onChromeAccent;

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

  /// Leaves air between the lines of details under a tile title.
  static final FTileStyleDelta _tile = .delta(
    contentStyle: .delta(subtitleTextStyle: .delta([.all(const .delta(height: 1.45))])),
  );

  /// ForUI theme of this palette.
  FThemeData get theme {
    final FColors colors = this.colors;
    final FThemeData base = FThemeData(
      colors: colors,
      touch: true,
      typography: FTypography(
        display: FTypeface.inherit(colors: colors, touch: true, fontFamily: serif),
        body: FTypeface.inherit(colors: colors, touch: true, fontFamily: sans),
      ),
    );
    return base.copyWith(
      tileStyles: .delta([.all(_tile)]),
      tileGroupStyle: .delta(tileStyles: .delta([.all(_tile)])),
      buttonStyles: .delta([
        .exact({.outline}, _actionButton(base, fill: foam, active: latte)),
        .exact({.secondary}, _actionButton(base, fill: latte, active: Color.lerp(latte, muted, .22)!)),
      ]),
    );
  }

  /// Draws an opaque action with an edge visible against the page, cards and timetable.
  FButtonSizeStyles _actionButton(FThemeData base, {required Color fill, required Color active}) {
    final BorderSide edge = BorderSide(color: Color.lerp(controlBorder, muted, .55)!, width: base.style.borderWidth);
    return FButtonSizeStyles.inherit(
      typography: base.typography,
      style: base.style,
      touch: true,
      foregroundColor: espresso,
      disabledForegroundColor: base.colors.disable(espresso),
      decoration: (radius) {
        final RoundedSuperellipseBorder shape = RoundedSuperellipseBorder(borderRadius: radius, side: edge);
        return .from(
          ShapeDecoration(color: fill, shape: shape),
          variants: {
            [.hovered, .pressed, .selected]: .shapeDelta(color: active),
            [.disabled, .selected.and(.disabled)]: .shapeDelta(
              color: base.colors.disable(fill, paper),
              shape: shape.copyWith(side: edge.copyWith(color: controlBorder)),
            ),
          },
        );
      },
    );
  }
}

/// Gives access to the palette of the current theme.
extension LattePaletteContext on BuildContext {
  /// Palette matching the brightness of the enclosing ForUI theme.
  LattePalette get palette => theme.colors.brightness == Brightness.dark ? LattePalette.dark : LattePalette.light;
}

/// Accent drawn on the chalkboard.
const chalkAccent = Color(0xff7e591e);

/// Serif family for titles.
const serif = 'DM Serif Text';

/// Sans-serif family for body text.
const sans = 'DM Sans';

/// Text sizes of the companion, taken from the web scale at 16 pixels.
///
/// Running text keeps the ForUI typography. These sizes are for text styled by hand.
abstract final class LatteTextSize {
  /// Tags, hours and small captions.
  static const double xs = 12;

  /// Secondary details under a title.
  static const double sm = 13;

  /// Labels and notes.
  static const double md = 14;

  /// Running text and subtitles.
  static const double body = 16;

  /// Serif titles of cards, sheets and dialogs.
  static const double title = 23;

  /// Serif headlines of the account and welcome screens.
  static const double headline = 28;

  /// Serif title at the top of a page.
  static const double page = 38;

  /// Serif title of the first welcome screen.
  static const double hero = 44;

  /// Results of activities on the class screen, readable from the back of the room.
  static const double boardValue = 34;

  /// Clocks and timers of the class screen.
  static const double boardClock = 56;
}

/// Font weights of the companion, matching `--weight-*` on the web. The bundled DM Sans has no
/// 650 weight, so the bold of the web is drawn with the closest static file.
abstract final class LatteWeight {
  /// Running text.
  static const FontWeight regular = FontWeight.w400;

  /// Secondary labels.
  static const FontWeight medium = FontWeight.w500;

  /// Labels, buttons and titles inside text.
  static const FontWeight semibold = FontWeight.w600;

  /// Emphasis, such as hours in the agenda.
  static const FontWeight bold = FontWeight.w700;
}

/// Spacing of the companion, taken from the web scale (`--space-1` to `--space-8`).
abstract final class LatteSpace {
  /// Between an icon and its text, or inside a tag.
  static const double xs = 4;

  /// Between closely related items.
  static const double sm = 8;

  /// Between the fields of a form.
  static const double md = 12;

  /// Around and between cards.
  static const double lg = 16;

  /// Inside large panels.
  static const double xl = 20;

  /// Between sections of a page.
  static const double xxl = 24;

  /// Before a new part of a page.
  static const double xxxl = 32;
}

/// Corner radii of the companion, taken from the web scale.
///
/// A surface nested in another takes the next size down, so that both corners stay concentric.
abstract final class LatteRadius {
  /// Tags and small markers.
  static const double xs = 4;

  /// Options and chips inside a control.
  static const double sm = 6;

  /// Controls, messages and thumbnails.
  static const double md = 8;

  /// Cards and panels.
  static const double lg = 12;

  /// Bottom sheets and large plates.
  static const double xl = 16;
}

/// Base style of serif titles, which take the color of the surrounding text unless given one.
const display = TextStyle(
  fontFamily: serif,
  height: 1.12,
  letterSpacing: -0.3,
);

/// Match the web icons while keeping a 45 dp touch target on mobile.
final headerStyle = FHeaderStyleDelta.delta(
  actionStyle: .delta(padding: const .value(.all(11)), iconStyle: .delta([.all(const .delta(size: 23))])),
);

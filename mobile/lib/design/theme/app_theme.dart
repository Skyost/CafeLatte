import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

// The web interface's tokens (packages/base/app/assets/styles/_base.scss), so both clients read as one product.
/// Page background.
const paper = Color(0xfffaf6f0);

/// Card and dialog surface.
const cream = Color(0xfffffdfa);

/// Body text.
const ink = Color(0xff2b1d16);

/// Secondary text.
const muted = Color(0xff6b5446);

/// Borders and hairlines.
const edge = Color(0xffe6dacb);

// Café palette: dark roast for structure, milk tones for surfaces, caramel and crema for accents.
/// Dark roast used for structure: titles, primary buttons and icons.
const espresso = Color(0xff2b1d16);

/// Medium roast for secondary structure.
const roast = Color(0xff64483a);

/// Milky tone for raised surfaces.
const latte = Color(0xffe3d1bc);

/// Pale milk tone for secondary surfaces.
const foam = Color(0xfff3e9dd);

/// Caramel accent, used for the bookmark of the chosen day.
const caramel = Color(0xffc59248);

/// Crema accent, used for service headings.
const crema = Color(0xffa3612a);

/// Destructive actions and errors.
const danger = Color(0xff944a38);

/// Background for dates during school vacations.
const vacationSurface = Color(0xffe2ecda);

/// Foreground for the school vacation label.
const vacationMark = Color(0xff516846);

/// Tracks and muted backgrounds.
const shade = Color(0xfff1e7db);

// The class screen imitates a real green chalkboard, whatever the notebook palette.
/// Green of the class screen, which imitates a real chalkboard whatever the notebook palette.
const chalkboard = Color(0xff203f35);

/// Accent drawn on the chalkboard.
const chalkAccent = Color(0xff7e591e);

/// Serif family for titles.
const serif = 'DM Serif Text';

/// Sans-serif family for body text.
const sans = 'DM Sans';

/// Base style of serif titles.
const display = TextStyle(
  fontFamily: serif,
  color: ink,
  height: 1.12,
  letterSpacing: -0.3,
);

final _colors = FColors(
  brightness: Brightness.light,
  systemOverlayStyle: SystemUiOverlayStyle.dark,
  barrier: const Color(0x552b1d16),
  background: paper,
  foreground: ink,
  primary: espresso,
  primaryForeground: cream,
  secondary: foam,
  secondaryForeground: espresso,
  muted: shade,
  mutedForeground: muted,
  destructive: danger,
  destructiveForeground: cream,
  error: danger,
  errorForeground: cream,
  card: cream,
  border: edge,
);

/// ForUI theme shared by every screen.
final latteTheme = FThemeData(
  colors: _colors,
  touch: true,
  typography: FTypography(
    display: FTypeface.inherit(colors: _colors, touch: true, fontFamily: serif),
    body: FTypeface.inherit(colors: _colors, touch: true, fontFamily: sans),
  ),
);

/// Header actions at the size of the web's icon buttons rather than ForUI's larger default.
final headerStyle = FHeaderStyleDelta.delta(
  actionStyle: .delta(iconStyle: .delta([.all(const .delta(size: 23))])),
);

// Generated from packages/shared/palette.ts by pnpm generate:shared.

part of 'app_theme.dart';

const _lightPalette = LattePalette._(
  brightness: Brightness.light,
  paper: Color(0xfffaf6f0),
  page: Color(0xfffffdfa),
  muted: Color(0xff6b5446),
  line: Color(0xffe6dacb),
  controlBorder: Color(0xffc4b8af),
  espresso: Color(0xff2b1d16),
  roast: Color(0xff64483a),
  latte: Color(0xffe3d1bc),
  foam: Color(0xfff3e9dd),
  caramel: Color(0xffc59248),
  crema: Color(0xffa3612a),
  danger: Color(0xff944637),
  onDanger: Color(0xfffffdfa),
  vacationSurface: Color(0xffe2ecda),
  vacationMark: Color(0xff516846),
  slate: Color(0xff3b4d5f),
  chrome: Color(0xff2b1d16),
  chromeRaised: Color(0xff4a352a),
  onChrome: Color(0xfff3e9dd),
  onChromeStrong: Color(0xfffffdfa),
  onChromeMuted: Color(0xffe3d1bc),
  onChromeAccent: Color(0xffdab98b),
  shadow: Color(0xff2b1d16),
);

const _darkPalette = LattePalette._(
  brightness: Brightness.dark,
  paper: Color(0xff18110d),
  page: Color(0xff211813),
  muted: Color(0xffbca796),
  line: Color(0xff3a2b22),
  controlBorder: Color(0xff493e36),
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
  slate: Color(0xff9fb6d2),
  chrome: Color(0xff0f0a07),
  chromeRaised: Color(0xff2a1e17),
  onChrome: Color(0xfff3e9dd),
  onChromeStrong: Color(0xfffffdfa),
  onChromeMuted: Color(0xffe3d1bc),
  onChromeAccent: Color(0xffdab98b),
  shadow: Color(0xff000000),
);

/// Class screen color that stays the same whatever the theme.
const boardGreen = Color(0xff213f34);

/// Class screen color that stays the same whatever the theme.
const boardSlate = Color(0xff344454);

/// Class screen color that stays the same whatever the theme.
const boardCaption = Color(0xff111111);

/// Class screen color that stays the same whatever the theme.
const boardCaptionInk = Color(0xffffffff);

/// Surface of a class screen module of [type], blended from [palette] as on the web.
Color moduleSurface(Object? type, LattePalette palette) => switch (type) {
  'clock' || 'analog' => Color.lerp(palette.page, palette.vacationMark, 0.2)!,
  'timer' || 'stopwatch' => Color.lerp(palette.page, palette.caramel, 0.25)!,
  'countdown' => Color.lerp(palette.page, palette.vacationSurface, 0.8)!,
  'steps' => Color.lerp(palette.page, palette.latte, 0.38)!,
  'lesson' => Color.lerp(palette.page, palette.crema, 0.1)!,
  'qr' => palette.page,
  'instruction' => palette.paper,
  'voice' => Color.lerp(palette.page, palette.slate, 0.18)!,
  'draw' || 'groups' => Color.lerp(palette.page, palette.caramel, 0.16)!,
  _ => palette.page,
};

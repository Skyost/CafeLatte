/** Daytime colors also used for printed agendas and classroom projection. */
const light = {
  /** Page background. */
  paper: '#faf6f0',
  /** Card and dialog surface. */
  page: '#fffdfa',
  /** Secondary text. */
  muted: '#6b5446',
  /** Borders and hairlines of cards. */
  line: '#e6dacb',
  /** Borders of buttons and fields, darker than `line` so that controls stand out from cards. */
  controlBorder: '#c4b8af',
  /** Dark roast in daytime, milk in the evening: body text, titles, primary buttons and icons. */
  espresso: '#2b1d16',
  /** Medium roast for secondary structure. */
  roast: '#64483a',
  /** Milky tone for raised surfaces. */
  latte: '#e3d1bc',
  /** Pale milk tone for secondary and muted surfaces. */
  foam: '#f3e9dd',
  /** Caramel accent, used for the bookmark of the chosen day. */
  caramel: '#c59248',
  /** Crema accent, used for service headings. */
  crema: '#a3612a',
  /** Destructive actions and errors. */
  danger: '#944637',
  /** Text on `danger`. */
  onDanger: '#fffdfa',
  /** Background for dates during school vacations. */
  vacationSurface: '#e2ecda',
  /** Foreground for the school vacation label. */
  vacationMark: '#516846',
  /** Roasted surface that stays dark in both themes: navigation, covers and featured cards. */
  chrome: '#2b1d16',
  /** Raised element on `chrome`. */
  chromeRaised: '#4a352a',
  /** Text on `chrome`. */
  onChrome: '#f3e9dd',
  /** Emphasized text on `chrome`. */
  onChromeStrong: '#fffdfa',
  /** Secondary text on `chrome`. */
  onChromeMuted: '#e3d1bc',
  /** Caramel softened with milk, for icons and marks on `chrome`. */
  onChromeAccent: '#dab98b',
  /** Base of shadows and overlays, which must darken in both themes. */
  shadow: '#2b1d16'
} as const

/** Evening colors: the same café tones with milk and roast swapped. Chrome surfaces sink a little deeper. */
const dark = {
  paper: '#18110d',
  page: '#211813',
  muted: '#bca796',
  line: '#3a2b22',
  controlBorder: '#493e36',
  espresso: '#f4e8d9',
  roast: '#d3b59b',
  latte: '#4c392d',
  foam: '#2f2219',
  caramel: '#d7a65f',
  crema: '#e7a974',
  danger: '#e48d78',
  onDanger: '#18110d',
  vacationSurface: '#303d2c',
  vacationMark: '#b3cda6',
  chrome: '#0f0a07',
  chromeRaised: '#2a1e17',
  // Roasted surfaces keep their pale lettering in both themes.
  onChrome: light.onChrome,
  onChromeStrong: light.onChromeStrong,
  onChromeMuted: light.onChromeMuted,
  onChromeAccent: light.onChromeAccent,
  shadow: '#000000'
} as const satisfies Record<keyof typeof light, string>

/**
 * Theme colors shared by the web and native notebook. After changing a value,
 * run `pnpm generate:shared` to update the SCSS properties and Dart colors.
 * Use `pnpm check:shared` to verify the generated files without rewriting them.
 */
export const palette = { light, dark } as const

/** Backgrounds of the class screen, which imitate a real board whatever the theme. */
export const board = {
  /** Green chalkboard, the default background. */
  green: '#213f34',
  /** Blue-grey slate. */
  slate: '#344454',
  /** Neutral caption behind credits and hints, readable on any board or photo. */
  caption: '#111111',
  /** Text of the captions. */
  captionInk: '#ffffff'
} as const

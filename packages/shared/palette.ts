/** Base swatches used in more than one role, including text on dark navigation. */
const espresso = '#2b1d16'
const page = '#fffdfa'
const foam = '#f3e9dd'
const latte = '#e3d1bc'
const darkPaper = '#18110d'

/** Daytime colors also used for printed agendas and classroom projection. */
const light = {
  /** Page background. */
  paper: '#faf6f0',
  /** Card and dialog surface. */
  page,
  /** Secondary text. */
  muted: '#6b5446',
  /** Borders and hairlines of cards. */
  line: '#e6dacb',
  /** Borders of buttons and fields, darker than `line` so that controls stand out from cards. */
  controlBorder: '#c4b8af',
  /** Dark roast in daytime, milk in the evening: body text, titles, primary buttons and icons. */
  espresso,
  /** Medium roast for secondary structure. */
  roast: '#64483a',
  /** Milky tone for raised surfaces. */
  latte,
  /** Pale milk tone for secondary and muted surfaces. */
  foam,
  /** Caramel accent, used for the bookmark of the chosen day. */
  caramel: '#c59248',
  /** Crema accent, used for service headings. */
  crema: '#a3612a',
  /** Destructive actions and errors. */
  danger: '#944637',
  /** Text on `danger`. */
  onDanger: page,
  /** Background for dates during school vacations. */
  vacationSurface: '#e2ecda',
  /** Foreground for the school vacation label. */
  vacationMark: '#516846',
  /** Blue-grey of the voice level module, readable on `page`. */
  slate: '#3b4d5f',
  /** Roasted surface that stays dark in both themes: navigation, covers and featured cards. */
  chrome: espresso,
  /** Raised element on `chrome`. */
  chromeRaised: '#4a352a',
  /** Text on `chrome`. */
  onChrome: foam,
  /** Emphasized text on `chrome`. */
  onChromeStrong: page,
  /** Secondary text on `chrome`. */
  onChromeMuted: latte,
  /** Caramel softened with milk, for icons and marks on `chrome`. */
  onChromeAccent: '#dab98b',
  /** Base of shadows and overlays, which must darken in both themes. */
  shadow: espresso
} as const

/** Evening colors: the same café tones with milk and roast swapped. Chrome surfaces sink a little deeper. */
const dark = {
  paper: darkPaper,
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
  onDanger: darkPaper,
  vacationSurface: '#303d2c',
  vacationMark: '#b3cda6',
  slate: '#9fb6d2',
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
 * Theme colors shared by the web applications and PDF exports. After changing a value,
 * run `pnpm generate:shared` to update the SCSS properties.
 * Use `pnpm check:shared` to verify the generated files without rewriting them.
 */
export const palette = { light, dark } as const

/** The printed artwork uses warmer paper and ruling than the application. */
export const artwork = {
  paper: '#f6efe6',
  rule: '#e8dccd'
} as const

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

/** A palette or board color, by its key in `light` or `board`. */
type TintColor = keyof typeof light | `board${Capitalize<keyof typeof board>}`

/** A color of the palette, or `amount` percent of `mix` blended into `base`, as CSS `color-mix()` does in sRGB. */
type Tint = TintColor | { mix: TintColor, amount: number, base: TintColor }

/**
 * Surface and label colors of each class screen module, so that a module keeps its tint on the
 * board and in its settings. Each module type lists the types sharing its tint.
 */
export const moduleTints: { types: string[], surface: Tint, label: Tint }[] = [
  // Clocks and voice levels mix theme colors rather than the board ones, which stay dark in both themes.
  {
    types: ['clock', 'analog'],
    surface: { mix: 'vacationMark', amount: 20, base: 'page' },
    label: { mix: 'vacationMark', amount: 70, base: 'espresso' }
  },
  { types: ['timer', 'stopwatch'], surface: { mix: 'caramel', amount: 25, base: 'page' }, label: 'roast' },
  { types: ['countdown'], surface: { mix: 'vacationSurface', amount: 80, base: 'page' }, label: 'vacationMark' },
  { types: ['steps'], surface: { mix: 'latte', amount: 38, base: 'page' }, label: 'roast' },
  {
    types: ['lesson'],
    surface: { mix: 'crema', amount: 10, base: 'page' },
    label: { mix: 'crema', amount: 80, base: 'espresso' }
  },
  { types: ['qr'], surface: 'page', label: 'muted' },
  { types: ['instruction'], surface: 'paper', label: 'muted' },
  {
    types: ['voice'],
    surface: { mix: 'slate', amount: 18, base: 'page' },
    label: { mix: 'slate', amount: 60, base: 'espresso' }
  },
  { types: ['draw', 'groups'], surface: { mix: 'caramel', amount: 16, base: 'page' }, label: 'roast' }
]

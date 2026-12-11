/** A rectangle in thousandths of the board's width and height, independent of the projector. */
export interface BoardFrame {
  /** Left edge measured from the left side of the board. */
  x: number
  /** Top edge measured from the top of the board. */
  y: number
  /** Horizontal span in the same 0–1000 coordinate system. */
  width: number
  /** Vertical span relative to board height. */
  height: number
}

/** Modules of a classroom screen, in the order the editor offers them. */
export const widgetTypes = [
  'clock', 'analog', 'timer', 'stopwatch', 'countdown', 'instruction', 'steps', 'lesson', 'voice', 'draw', 'groups', 'qr'
] as const

/** Each module keeps its grid and free settings when the teacher switches modes. */
export interface BoardWidget {
  /**
   * Instance identifier for moving a module or updating its state independently of other modules of
   * the same type.
   */
  id: string
  /** Selects the module renderer and its configuration fields. */
  type: typeof widgetTypes[number]
  /** Display seconds on this clock. Older layouts display hours and minutes. */
  showSeconds?: boolean
  /** Expected voice level shown to the class. */
  voice?: 'silent' | 'whisper' | 'discussion'
  /** Entries already selected in the current round, in draw order. */
  drawn?: string[]
  /** Instruction, roster, steps or the event of a countdown, depending on the module. */
  text?: string
  /** Address opened by a QR code. */
  url?: string
  /** Local day a countdown leads to, as YYYY-MM-DD. */
  date?: string
  /** Whether the roster is split into a number of groups or into groups of a given size. */
  groupBy?: 'count' | 'size'
  /** Number of groups, or number of members per group. */
  groupValue?: number
  /** Groups formed during class. */
  groups?: string[][]
  /** Zero-based index of the step in progress. */
  step?: number
  /** Whole minutes of a timer's starting duration (five by default). */
  minutes?: number
  /** Additional seconds of a timer's starting duration (zero by default). */
  seconds?: number
  /** Number of grid columns occupied by the module. Defaults to one. */
  span?: number
  /** Start a fresh grid row before this module when the current row already has content. */
  newRow?: boolean
  /** Free-placement rectangle. Missing positions can be seeded from the grid. */
  frame?: BoardFrame
}

/** Initial duration in seconds, including timers saved with only whole minutes. */
export function timerSeconds(widget: BoardWidget) {
  return (widget.minutes ?? 5) * 60 + (widget.seconds ?? 0)
}

/** Changes a module makes during class, which are not edits of the screen. */
export type BoardPlay = Pick<BoardWidget, 'voice' | 'drawn' | 'step' | 'groups'>

/** Grid mode lays out modules in reading order. Free mode uses each module’s saved rectangle. */
export type BoardMode = 'grid' | 'free'

/** Stored layouts predate placement modes and default to the regular grid. */
export interface BoardLayout {
  /** Omitted by older layouts, which use grid placement. */
  mode?: BoardMode
  /** Chalkboard color or daily image source selected for this screen. */
  background?: 'chalk' | 'slate' | 'bing' | 'nasa' | 'met' | 'cleveland'
  /** How a daily image fits its viewport, independently of module placement. */
  backgroundFit?: 'cover' | 'contain'
  /** Opacity of card surfaces as a percentage, fully opaque by default. */
  cardOpacity?: number
  /** Show module headings in the editor preview and in projection by default. */
  showModuleTitles?: boolean
  /** Align dragged handles to nearby guides in the free editor by default. */
  snap?: boolean
  /** Number of equal tracks used to calculate grid cells. */
  columns: number
  /** Saved module order used for grid placement and when initializing free positions. */
  widgets: BoardWidget[]
}

/** Place modules in reading order, wrapping at the requested break or when the row is full. */
export function gridCells(widgets: BoardWidget[], columns: number) {
  let row = 0, column = 0
  return widgets.map((widget) => {
    const span = Math.min(widget.span ?? 1, columns)
    if (column > 0 && (widget.newRow || column + span > columns)) {
      row++
      column = 0
    }
    const cell = { row, column, span }
    column += span
    return cell
  })
}

/** Seed missing free positions from the grid once, retaining every previously placed module. */
export function placeWidgets(widgets: BoardWidget[], columns: number) {
  const cells = gridCells(widgets, columns)
  const rows = Math.max(2, (cells.at(-1)?.row ?? 0) + 1)
  for (const [i, widget] of widgets.entries()) {
    const { row, column, span } = cells[i]!
    widget.frame ??= {
      x: Math.floor(column * 1000 / columns) + 6,
      y: Math.floor(row * 1000 / rows) + 3,
      width: Math.floor(span * 1000 / columns) - 12,
      height: Math.floor(1000 / rows) - 6
    }
  }
}

/** Reject invalid or off-canvas coordinates before importing or storing a layout. */
export function validFrame(frame: BoardFrame | null) {
  if (!frame || typeof frame !== 'object') {
    return false
  }
  const { x, y, width, height } = frame
  return [x, y, width, height].every(Number.isInteger)
    && x >= 0 && y >= 0 && width >= 1 && height >= 1 && x + width <= 1000 && y + height <= 1000
}

/** Apply a drag or a keyboard nudge without moving any edge past the board. */
export function adjustFrame(start: BoardFrame, dx: number, dy: number, resize: boolean): BoardFrame {
  const bound = (n: number, min: number, max: number) => Math.max(min, Math.min(Math.round(n), max))
  if (resize) {
    return {
      ...start,
      width: bound(start.width + dx, Math.min(start.width, 160), 1000 - start.x),
      height: bound(start.height + dy, Math.min(start.height, 120), 1000 - start.y)
    }
  }
  return {
    ...start,
    x: bound(start.x + dx, 0, 1000 - start.width),
    y: bound(start.y + dy, 0, 1000 - start.height)
  }
}

/**
 * Coordinates of the vertical and horizontal alignment guides to draw during a drag, in thousandths
 * of the board.
 */
export interface BoardGuides {
  /** Horizontal position of the vertical guide. Omitted when no horizontal alignment was found. */
  x?: number
  /** Vertical position of the horizontal guide. Omitted when no vertical alignment was found. */
  y?: number
}

/** Edges and centers that stay fixed for the duration of a drag. */
export function alignmentTargets(neighbors: BoardFrame[]) {
  const x = [500, 0, 1000], y = [500, 0, 1000]
  for (const { x: left, y: top, width, height } of neighbors) {
    x.push(left, left + width / 2, left + width)
    y.push(top, top + height / 2, top + height)
  }
  return { x, y }
}

/** Snap only reachable edges (and centers when moving), within six screen pixels. */
export function snapFrame(start: BoardFrame, dx: number, dy: number, resize: boolean, targets: ReturnType<typeof alignmentTargets>, area: { width: number, height: number }) {
  const frame = adjustFrame(start, dx, dy, resize)
  const guides: BoardGuides = {}
  function align(axis: 'x' | 'y', size: 'width' | 'height', delta: number, minimum: number) {
    const field = resize ? size : axis
    const leading = frame[axis], length = frame[size]
    const anchors = resize ? [leading + length] : [leading + length / 2, leading, leading + length]
    const lower = resize ? Math.min(start[size], minimum) : 0
    const upper = 1000 - (resize ? leading : length)
    let nearest = Infinity, best = frame[field]
    const tolerance = delta === 0 ? 0 : 6000 / area[size]
    for (const guide of targets[axis]) {
      for (const anchor of anchors) {
        const distance = Math.abs(guide - anchor)
        const candidate = Math.round(frame[field] + guide - anchor)
        if (distance <= tolerance && distance < nearest && candidate >= lower && candidate <= upper) {
          nearest = distance
          guides[axis] = guide
          best = candidate
        }
      }
    }
    frame[field] = best
  }
  align('x', 'width', dx, 160)
  align('y', 'height', dy, 120)
  return { frame, guides }
}

/** Distinct non-empty lines of a roster, keyed by their lower case spelling. */
function rosterEntries(text: string | null = '') {
  const entries = new Map<string, string>()
  for (const line of (text ?? '').split('\n')) {
    const label = line.trim()
    if (label && !entries.has(label.toLowerCase())) {
      entries.set(label.toLowerCase(), label)
    }
  }
  return entries
}

/** Match distinct lines to the current round, preserving the spelling in the roster. */
export function drawRound(text: string | null = '', drawn: string[] = []) {
  const entries = rosterEntries(text)
  const selected: string[] = []
  for (const previous of drawn) {
    const key = previous.toLowerCase()
    const label = entries.get(key)
    if (label) {
      selected.push(label)
      entries.delete(key)
    }
  }
  return { selected, remaining: [...entries.values()] }
}

/** Append one uniformly selected remaining entry; an exhausted round stays complete. */
export function drawNext(widget: BoardWidget) {
  const { selected, remaining } = drawRound(widget.text, widget.drawn)
  if (remaining.length) {
    selected.push(remaining[Math.floor(Math.random() * remaining.length)]!)
  }
  return selected
}

/** Shuffle the roster into balanced groups, by number of groups or by number of members. */
export function formGroups(widget: BoardWidget, random = Math.random) {
  const entries = [...rosterEntries(widget.text).values()]
  for (let i = entries.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1))
    ;[entries[i], entries[j]] = [entries[j]!, entries[i]!]
  }
  const value = widget.groupValue ?? 2
  const count = Math.min(entries.length, widget.groupBy === 'size' ? Math.ceil(entries.length / value) : value)
  const groups: string[][] = Array.from({ length: count }, () => [])
  entries.forEach((entry, i) => groups[i % count]!.push(entry))
  return groups
}

/** Groups still matching the roster after an edit, with the spelling of the roster. */
export function currentGroups(widget: BoardWidget) {
  const entries = rosterEntries(widget.text)
  return (widget.groups ?? [])
    .map(group => group.flatMap(name => entries.get(name.toLowerCase()) ?? []))
    .filter(group => group.length)
}

/** Non-empty lines of a list of steps, with the step in progress kept within the list. */
export function stepList(widget: BoardWidget) {
  const steps = (widget.text ?? '').split('\n').map(line => line.trim()).filter(Boolean)
  return { steps, current: Math.max(0, Math.min(widget.step ?? 0, steps.length - 1)) }
}

/** Whether a string is a real calendar day written as YYYY-MM-DD. */
export function validDay(value: unknown): value is string {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    return false
  }
  const [year, month, day] = value.split('-').map(Number) as [number, number, number]
  const date = new Date(Date.UTC(year, month - 1, day))
  return date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 && date.getUTCDate() === day
}

/** Whole days from the local day of [now] to [day], negative once the day has passed. */
export function daysUntil(day: string, now: Date) {
  const [year, month, date] = day.split('-').map(Number) as [number, number, number]
  return Math.round((Date.UTC(year, month - 1, date) - Date.UTC(now.getFullYear(), now.getMonth(), now.getDate())) / 86_400_000)
}

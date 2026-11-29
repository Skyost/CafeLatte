/** A rectangle in thousandths of the board's width and height, independent of the projector. */
export interface BoardFrame {
  x: number
  y: number
  width: number
  height: number
}

/** Each module keeps its grid and free settings when the teacher switches modes. */
export interface BoardWidget {
  id: string
  type: 'clock' | 'timer' | 'instruction' | 'voice' | 'draw'
  /** Expected voice level shown to the class. */
  voice?: 'silent' | 'whisper' | 'discussion'
  /** Entries already selected in the current round, in draw order. */
  drawn?: string[]
  text?: string
  minutes?: number
  span?: number
  newRow?: boolean
  frame?: BoardFrame
}

export type BoardMode = 'grid' | 'free'

/** Stored layouts predate placement modes and default to the regular grid. */
export interface BoardLayout {
  mode?: BoardMode
  background?: 'chalk' | 'slate' | 'bing' | 'nasa' | 'met'
  columns: number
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
  if (!frame || typeof frame !== 'object') return false
  const { x, y, width, height } = frame
  return [x, y, width, height].every(Number.isInteger)
    && x >= 0 && y >= 0 && width >= 1 && height >= 1 && x + width <= 1000 && y + height <= 1000
}

/** Apply a drag or a keyboard nudge without moving any edge past the board. */
export function adjustFrame(start: BoardFrame, dx: number, dy: number, resize: boolean): BoardFrame {
  const bound = (n: number, min: number, max: number) => Math.max(min, Math.min(Math.round(n), max))
  if (resize) return {
    ...start,
    width: bound(start.width + dx, Math.min(start.width, 160), 1000 - start.x),
    height: bound(start.height + dy, Math.min(start.height, 120), 1000 - start.y)
  }
  return {
    ...start,
    x: bound(start.x + dx, 0, 1000 - start.width),
    y: bound(start.y + dy, 0, 1000 - start.height)
  }
}

/** Match distinct lines to the current round, preserving the spelling in the roster. */
export function drawRound(text: string | null = '', drawn: string[] = []) {
  const entries = new Map<string, string>()
  for (const line of (text ?? '').split('\n')) {
    const label = line.trim()
    if (label && !entries.has(label.toLowerCase())) entries.set(label.toLowerCase(), label)
  }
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
  if (remaining.length) selected.push(remaining[Math.floor(Math.random() * remaining.length)]!)
  return selected
}

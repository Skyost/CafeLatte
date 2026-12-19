import { timetableTitle, type PlannerItem } from './planner.ts'

/** Agenda entries only. Notes, journal blocks and attachments never leave the notebook. */
export const calendarKinds = ['lesson', 'meeting', 'council', 'task'] as const
export type CalendarKind = typeof calendarKinds[number]
export interface CalendarSettings {
  id: string | null
  kinds: CalendarKind[]
  path: string | null
}

export function calendarEntryId(value: unknown): value is string {
  return typeof value === 'string' && /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(value)
}

export function activeCalendarEntry(data: PlannerItem['data']) {
  return calendarKinds.some(kind => kind === data.kind)
    && data.sourceStatus !== 'cancelled' && data.sourceStatus !== 'absent'
    && !(data.kind === 'task' && data.done)
}

function utc(value: Date) {
  return value.toISOString().replace(/[-:]/g, '').replace(/\.\d+Z$/, 'Z')
}

// RFC 5545 TEXT escapes. Never allow a user-supplied line break to start a new property.
function text(value: string) {
  return value.replace(/[\\;,]/g, '\\$&').replace(/\r\n?|\n/g, '\\n').replace(/\p{Cc}/gu, '')
}

// Fold at 75 UTF-8 bytes including the continuation space, keeping code points whole.
function fold(line: string) {
  if (line.length <= 75 && /^[ -~]*$/.test(line)) {
    return line
  }
  let result = '', bytes = 0
  for (const char of line) {
    const code = char.codePointAt(0)!
    const size = code < 128 ? 1 : code < 2048 ? 2 : code < 65536 ? 3 : 4
    if (bytes + size > 75) {
      result += '\r\n '
      bytes = 1
    }
    result += char
    bytes += size
  }
  return result
}

/** One file for a manual copy or a complete snapshot for a read-only subscription. */
export function exportCalendar(items: PlannerItem[], origin: string, now = new Date()) {
  const lines = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Cafe Latte//Carnet//FR', 'X-WR-CALNAME:Café Latte']
  const stamp = utc(now)
  for (const item of items) {
    const { id, revision, data } = item
    if (item.deleted || !calendarEntryId(id) || !data.start || !activeCalendarEntry(data)) {
      continue
    }
    const title = text([timetableTitle(data), data.group].filter(Boolean).join(' · '))
    const start = utc(new Date(data.start))
    const end = data.end && utc(new Date(data.end))
    const url = new URL('/carnet?evenement=' + id, origin)
    lines.push('BEGIN:VEVENT', 'UID:' + id + '@' + url.hostname, 'SEQUENCE:' + revision,
      'DTSTAMP:' + stamp, 'DTSTART:' + start)
    if (end && end > start) {
      lines.push('DTEND:' + end)
    }
    // Some readers expose only the description, others have a dedicated URL field.
    lines.push('SUMMARY:' + title, 'CLASS:PRIVATE', 'URL:' + url.href, 'DESCRIPTION:Ouvrir la fiche dans Café Latte — ' + url.href)
    if (data.location) {
      lines.push('LOCATION:' + text(data.location))
    }
    const minutes = data.reminderMinutes
    if (minutes != null && Number.isInteger(minutes) && minutes >= 0 && minutes <= 43200) {
      lines.push('BEGIN:VALARM', 'ACTION:DISPLAY', 'DESCRIPTION:' + title,
        'TRIGGER:' + (minutes ? '-PT' + minutes + 'M' : 'PT0S'), 'END:VALARM')
    }
    lines.push('END:VEVENT')
  }
  lines.push('END:VCALENDAR', '')
  return lines.map(fold).join('\r\n')
}

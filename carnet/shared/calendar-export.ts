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

function entryTitle(data: PlannerItem['data']) {
  return [timetableTitle(data), data.group].filter(Boolean).join(' · ')
}

function entryUrl(id: string, origin: string) {
  return new URL('/carnet?evenement=' + id, origin)
}

// Outlook keeps the plus signs URLSearchParams would write for spaces.
function webLink(base: string, query: Record<string, string>) {
  return base + '?' + Object.entries(query).map(([key, value]) => key + '=' + encodeURIComponent(value)).join('&')
}

/** Online calendars that accept a prefilled event. The teacher confirms the addition there. */
export function calendarEventLinks({ id, data }: PlannerItem, origin: string) {
  const start = new Date(data.start!)
  const end = data.end && Date.parse(data.end) > start.getTime() ? new Date(data.end) : start
  const title = entryTitle(data), location = data.location || ''
  const details = 'Ouvrir la fiche dans Café Latte — ' + entryUrl(id, origin).href
  return {
    google: webLink('https://calendar.google.com/calendar/render', {
      action: 'TEMPLATE', text: title, dates: utc(start) + '/' + utc(end), location, details
    }),
    outlook: webLink('https://outlook.live.com/calendar/0/deeplink/compose', {
      path: '/calendar/action/compose', rru: 'addevent', subject: title,
      startdt: start.toISOString(), enddt: end.toISOString(), location, body: details
    })
  }
}

/** Subscription links for a private feed. The app link opens the calendar registered on the device. */
export function calendarSubscriptionLinks(feed: string) {
  const app = feed.replace(/^https?:/, 'webcal:')
  return {
    app,
    google: webLink('https://calendar.google.com/calendar/r', { cid: app }),
    outlook: webLink('https://outlook.live.com/calendar/0/addfromweb', { url: feed, name: 'Café Latte' })
  }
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
    const title = text(entryTitle(data))
    const start = utc(new Date(data.start))
    const end = data.end && utc(new Date(data.end))
    const url = entryUrl(id, origin)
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

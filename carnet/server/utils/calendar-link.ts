import type { H3Event } from 'h3'
import type { CalendarSettings } from '../../shared/calendar-export'

export interface CalendarLink {
  calendar_id: string | null
  calendar_kinds: string | null
}

/** Only an authenticated owner can retrieve the signed URL. Revocation clears its random ID. */
export async function calendarSettings(event: H3Event, row: CalendarLink): Promise<CalendarSettings> {
  const id = row.calendar_id
  return {
    id,
    kinds: row.calendar_kinds ? JSON.parse(row.calendar_kinds) : [],
    path: id ? '/api/calendar.ics?key=' + id + '.' + await sign(event, 'calendar:' + id) : null
  }
}

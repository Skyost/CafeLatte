import { database } from '#platform'
import type { CalendarLink } from '../utils/calendar-link'

export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  const [row] = await (await database(event)).rows<CalendarLink>(
    'SELECT calendar_id,calendar_kinds FROM notebook_accounts WHERE email=? AND id=?', email, event.context.notebookId)
  if (!row) {
    problem(401, 'Rouvrez votre carnet.')
  }
  return calendarSettings(event, row)
})

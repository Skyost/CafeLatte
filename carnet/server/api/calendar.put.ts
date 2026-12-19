import { database } from '#platform'
import { calendarKinds } from '../../shared/calendar-export'
import type { CalendarLink } from '../utils/calendar-link'

/** An update from an old tab must never reactivate a revoked subscription. */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  const { id, kinds } = event.context.input ?? {}
  if ((id !== null && (typeof id !== 'string' || !/^[a-f0-9]{32}$/.test(id)))
    || !Array.isArray(kinds) || !kinds.length || kinds.length > calendarKinds.length
    || kinds.some(kind => !calendarKinds.includes(kind)) || new Set(kinds).size !== kinds.length) {
    problem(400, 'Choisissez les événements à inclure dans le calendrier.')
  }
  await requireSubscription(event, email)
  const [row] = await (await database(event)).rows<CalendarLink>(
    `UPDATE notebook_accounts SET calendar_id=?,calendar_kinds=?
     WHERE email=? AND id=? AND calendar_id IS ? RETURNING calendar_id,calendar_kinds`,
    id ?? hex(crypto.getRandomValues(new Uint8Array(16))), JSON.stringify(kinds), email, event.context.notebookId, id)
  if (!row) {
    problem(409, 'Le lien a changé. Actualisez la page avant de réessayer.')
  }
  return calendarSettings(event, row)
})

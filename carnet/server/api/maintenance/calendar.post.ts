import { database } from '#platform'
import { timingSafeEqual } from 'node:crypto'
import { Buffer } from 'node:buffer'

/**
 * Run the scheduled calendar refresh from an external scheduler using the instance maintenance
 * credential. An unconfigured endpoint returns 404.
 */
export default defineEventHandler(async (event) => {
  const key = instanceConfig(event).calendar.cronSecret
  if (!key || key.length < 32) {
    problem(404, 'Actualisation planifiée désactivée.')
  }
  const supplied = Buffer.from(getHeader(event, 'authorization') || '')
  const expected = Buffer.from('Bearer ' + key)
  if (supplied.length !== expected.length || !timingSafeEqual(supplied, expected)) {
    problem(403, 'Accès refusé.')
  }
  const minutes = instanceConfig(event).calendar.refreshMinutes
  if (!Number.isSafeInteger(minutes) || minutes < 5) {
    problem(503, 'Intervalle de calendrier invalide.')
  }
  return refreshDueCalendars(event, await database(event), minutes * 60_000)
})

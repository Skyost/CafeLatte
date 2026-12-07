import type { H3Event } from 'h3'
import { database } from '#platform'

export default defineTask({
  meta: {
    description: 'Actualiser les emplois du temps arrivés à échéance.'
  },
  async run({ context }) {
    const minutes = instanceConfig({ context }).calendar.refreshMinutes
    if (!Number.isSafeInteger(minutes) || minutes < 5) throw new Error('Intervalle de calendrier invalide.')
    // Calendar refreshes read only the configuration and bindings carried by the task context.
    const event = { context } as H3Event
    return { result: await refreshDueCalendars(event, await database(event), minutes * 60_000) }
  }
})

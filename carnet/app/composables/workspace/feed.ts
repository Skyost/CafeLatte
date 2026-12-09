import { action, api } from './api'
import { syncJournalNow } from './journal'
import { loadRemote } from './remote'
import { feedConnected, onClear, session } from './state'

let lastFeed = 0
onClear(() => {
  lastFeed = 0
})

/** Remember when the server last read the PRONOTE calendar feed. */
export function feedRead(at: number) {
  lastFeed = at
}

/** Whether the background refresh of the calendar feed is due again. */
export const feedStale = () => feedConnected.value && Date.now() - lastFeed >= 15 * 60_000

export function connectFeed(url: string) {
  return action(async () => {
    const generation = session.generation
    const { changed } = await api<{ changed: number }>('integrations/pronote', 'POST', { url })
    if (generation === session.generation) {
      feedConnected.value = true
      lastFeed = Date.now()
      await loadRemote()
    }
    return changed
  })
}

/** Read the calendar feed again. A forced refresh also rereads the lessons flagged by the journal. */
export async function refreshFeedNow(force: boolean, portal?: string) {
  const generation = session.generation
  const { changed } = await api<{ changed: number }>('integrations/pronote/refresh', 'POST', { force, portal })
  if (generation === session.generation) {
    lastFeed = Date.now()
    if (force) await syncJournalNow(true, portal)
    else await loadRemote()
  }
  return changed
}

export function refreshFeed(force = false, portal?: string) {
  return action(() => refreshFeedNow(force, portal))
}

export function disconnectFeed() {
  return action(async () => {
    const generation = session.generation
    await api('integrations/pronote', 'DELETE')
    if (generation === session.generation) feedConnected.value = false
  })
}

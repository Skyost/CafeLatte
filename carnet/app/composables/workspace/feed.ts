import { action, api } from './api'
import { syncJournalNow } from './journal'
import { loadRemote } from './remote'
import { feedConnected, onClear, ticket } from './state'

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
    const generation = ticket.generation
    const { changed } = await api<{ changed: number }>('integrations/pronote', 'POST', { url })
    if (generation === ticket.generation) {
      feedConnected.value = true
      lastFeed = Date.now()
      await loadRemote()
    }
    return changed
  })
}

/** Read the calendar feed again. A forced refresh also rereads the lessons flagged by the journal. */
export async function refreshFeedNow(force: boolean, portal?: string) {
  const generation = ticket.generation
  const { changed } = await api<{ changed: number }>('integrations/pronote/refresh', 'POST', { force, portal })
  let journalNotice: string | undefined
  if (generation === ticket.generation) {
    lastFeed = Date.now()
    if (force) {
      journalNotice = await syncJournalNow(true, portal)
    }
    else {
      await loadRemote()
    }
  }
  if (journalNotice) {
    return { changed, message: 'Emploi du temps actualisé. ' + journalNotice, partial: true }
  }
  const message = changed ? changed + (changed === 1 ? ' cours ajouté ou actualisé.' : ' cours ajoutés ou actualisés.') : 'Vos cours PRONOTE sont à jour.'
  return { changed, message, partial: false }
}

export function refreshFeed(force = false, portal?: string) {
  return action(() => refreshFeedNow(force, portal))
}

export function disconnectFeed() {
  return action(async () => {
    const generation = ticket.generation
    await api('integrations/pronote', 'DELETE')
    if (generation === ticket.generation) {
      feedConnected.value = false
    }
  })
}

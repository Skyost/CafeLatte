import { entryDraftPrefix } from '~/composables/useEntryDraft'
import { ApiError, isJournalBusy } from '~/utils/api-response'
import { clearDraftFiles } from '~/utils/lesson-files'
import { action, api } from './api'
import { feedRead, feedStale, refreshFeedNow } from './feed'
import { journalStale, syncJournalNow } from './journal'
import { loadRemote } from './remote'
import { clear, email, erasedNotice, error, feedConnected, hasLocalNotebook, mode, records, schoolCalendar, ticket, syncError } from './state'
import { accountIdKey, clearNotebookCache, lastOwnerKey, localCreatedKey, localKey, localRows, notebookSession, preferenceKey } from './storage'

/** Open the notebook stored in this browser. */
export function loadLocal() {
  erasedNotice.value = ''
  const stored = localRows()
  // Remember even an empty notebook after closing it or signing in to an account.
  localStorage.setItem(localCreatedKey, '1')
  hasLocalNotebook.value = true
  clear()
  mode.value = 'local'
  records.value = stored
  localStorage.setItem(preferenceKey, 'local')
}

/** Open the notebook of a signed-in account, forgetting the cache of a previous account at this address. */
async function account(address: string, id?: string) {
  erasedNotice.value = ''
  if (id) {
    const previous = localStorage.getItem(accountIdKey(address))
    if (previous && previous !== id) {
      await clearNotebookCache(address)
    }
    localStorage.setItem(accountIdKey(address), id)
  }
  localStorage.setItem(lastOwnerKey, address)
  clear()
  mode.value = 'account'
  email.value = address
  localStorage.removeItem(preferenceKey)
  const revision = ticket.generation
  const [, feed] = await Promise.all([
    loadRemote(),
    api<{ connected: boolean, linkedSchool: boolean, lastRefresh: number }>('integrations/pronote')
  ])
  if (revision !== ticket.generation) {
    return
  }
  feedConnected.value = feed.connected
  schoolCalendar.value = feed.linkedSchool
  feedRead(feed.lastRefresh)
  backgroundSync()
}

let backgroundSession: number | undefined
/** Refresh the calendar feed and the lesson journal when they are due, while the page is visible. */
async function backgroundSync() {
  const generation = ticket.generation
  if (mode.value !== 'account' || document.hidden || backgroundSession === generation) {
    return
  }
  backgroundSession = generation
  let syncIssue: unknown
  function report(errorCaught: unknown) {
    if (generation !== ticket.generation) {
      return
    }
    if (isJournalBusy(errorCaught) || (errorCaught instanceof ApiError && errorCaught.status === 402)) {
      return
    }
    syncIssue = errorCaught
  }
  try {
    if (feedStale()) {
      await refreshFeedNow(false).catch(report)
    }
    if (generation === ticket.generation && journalStale()) {
      await syncJournalNow().catch(report)
      if (generation === ticket.generation) {
        syncError.value = syncIssue
      }
    }
    else if (generation === ticket.generation && syncIssue) {
      syncError.value = syncIssue
    }
  }
  finally {
    if (backgroundSession === generation) {
      backgroundSession = undefined
    }
  }
}

/** Follow the other tabs and the visibility of the page, then reopen the last notebook. */
export async function init() {
  function detectLocalNotebook() {
    // Older notebooks can have saved entries without a creation marker.
    hasLocalNotebook.value = localCreatedKey in localStorage || localKey in localStorage
  }
  detectLocalNotebook()
  window.addEventListener('storage', (e) => {
    if (e.storageArea === localStorage && (e.key === localCreatedKey || e.key === localKey || e.key === null)) {
      detectLocalNotebook()
    }
    if ((mode.value === 'local' && e.key === localCreatedKey && e.newValue === null)
      || (mode.value === 'account' && e.key === accountIdKey(email.value) && e.newValue === null)) {
      clear()
    }
    if (mode.value === 'local' && e.key === localKey) {
      void action(async () => {
        records.value = localRows()
      }).catch(() => {})
    }
  })
  document.addEventListener('visibilitychange', backgroundSync)
  window.addEventListener('online', backgroundSync)
  window.setInterval(backgroundSync, 60_000)
  await restoreSession()
}

/** Retry the initial session check without attaching another set of listeners. */
export async function restoreSession() {
  error.value = undefined
  mode.value = 'loading'
  if (localStorage.getItem(preferenceKey) === 'local') {
    loadLocal()
    return
  }
  try {
    const me = await api<{ email: string, accountId?: string }>('auth/me')
    await account(me.email, me.accountId)
  }
  catch (e) {
    if (e instanceof ApiError && (e.status === 401 || e.code === 'account_deleted')) {
      clear()
    }
    else {
      mode.value = 'unavailable'
      error.value = e
    }
  }
}

/** Verify connectivity with a read; a failed save or publication must not be replayed here. */
export function checkConnection() {
  return action(async () => {
    await loadRemote()
    syncError.value = undefined
  })
}

export function requestCode(address: string, challengeToken?: string) {
  return action(() => api('auth/request', 'POST', { email: address, challengeToken }))
}

export function verifyCode(address: string, code: string, rememberMe: boolean) {
  return action(async () => {
    const result = await api<{ email: string, accountId?: string }>('auth/verify', 'POST', { email: address, code, rememberMe })
    await account(result.email, result.accountId)
  })
}

export function logout() {
  return action(async () => {
    if (mode.value === 'account') {
      const prefix = entryDraftPrefix(email.value)
      await api('auth/logout', 'POST')
      await clearDraftFiles(prefix).catch(() => {})
      for (const key of Object.keys(localStorage)) {
        if (key.startsWith(prefix)) {
          localStorage.removeItem(key)
        }
      }
    }
    localStorage.removeItem(lastOwnerKey)
    localStorage.removeItem(preferenceKey)
    clear()
  })
}

/** Erase the notebook shown by the confirmation dialog, preserving other notebooks on this browser. */
export function eraseNotebook(owner: string) {
  return action(async () => {
    const { local, check } = notebookSession()
    if (owner !== (local ? 'local' : email.value)) {
      throw Error('Le carnet ouvert a changé.')
    }
    const erase = async () => {
      check()
      if (!local) {
        await api('auth/account', 'DELETE', { confirmEmail: owner })
      }
      await clearNotebookCache(owner)
      erasedNotice.value = local ? 'Votre carnet local a été supprimé.' : 'Votre compte a été supprimé.'
      localStorage.removeItem(preferenceKey)
      clear()
    }
    await (local && navigator.locks ? navigator.locks.request(localKey, erase) : erase())
  })
}

/** Reread the open notebook and, for an account, exchange with the lesson journal. */
export function refresh() {
  return action(async () => {
    if (mode.value === 'local') {
      records.value = localRows()
    }
    else if (mode.value === 'account') {
      await loadRemote()
      await syncJournalNow()
      syncError.value = undefined
    }
  })
}

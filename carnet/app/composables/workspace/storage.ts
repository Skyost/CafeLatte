import { type PlannerItem, validateItem } from '#shared/planner'
import { entryDraftPrefix } from '~/composables/useEntryDraft'
import { clearDraftFiles, clearLocalDocuments } from '~/utils/lesson-files'
import { hasLocalNotebook, mode, records, ticket } from './state'

export const localKey = 'cafe-latte.local.v1'
export const localCreatedKey = 'cafe-latte.local.created'
export const lastOwnerKey = 'cafe-latte.session.owner'
export const accountIdKey = (owner: string) => 'cafe-latte.account:' + owner
export const preferenceKey = 'cafe-latte.mode'

/** Read the notebook stored in this browser. */
export function localRows(): PlannerItem[] {
  const value: unknown = JSON.parse(localStorage.getItem(localKey) || '[]')
  if (!Array.isArray(value) || value.some(x => !x?.id || !x.revision || validateItem(x.data))) {
    throw new Error('Impossible de lire l’agenda de ce navigateur.')
  }
  return value
}

/** Remove private drafts, files and the identity of this notebook only. */
export async function clearNotebookCache(owner: string) {
  const prefix = entryDraftPrefix(owner)
  await clearDraftFiles(prefix)
  for (const key of Object.keys(localStorage)) {
    if (key.startsWith(prefix)) {
      localStorage.removeItem(key)
    }
  }
  localStorage.removeItem('cafe-latte:portal:' + owner)
  if (owner === 'local') {
    await clearLocalDocuments()
    localStorage.removeItem(localKey)
    localStorage.removeItem(localCreatedKey)
    hasLocalNotebook.value = false
  }
  else {
    localStorage.removeItem(accountIdKey(owner))
    if (localStorage.getItem(lastOwnerKey) === owner) {
      localStorage.removeItem(lastOwnerKey)
    }
  }
}

/** Bind every asynchronous step to the notebook that initiated the transfer. */
export function notebookSession() {
  const opened = ticket.generation
  const local = mode.value === 'local'
  function check() {
    if (opened !== ticket.generation || (local ? !localStorage.getItem(localCreatedKey) : mode.value !== 'account')) {
      throw Error('Le carnet ouvert a changé.')
    }
  }
  check()
  return { local, check }
}

/** Read the latest local notebook under the shared lock and commit a whole edit in one write.
 * Throwing during validation or a quota failure leaves both the stored and displayed notebook intact.
 */
export function updateLocal<T>(edit: (rows: Map<string, PlannerItem>) => { changed: boolean, result: T }) {
  const { local, check } = notebookSession()
  function update() {
    check()
    if (!local) {
      throw Error('Le carnet ouvert a changé.')
    }
    const rows = new Map(localRows().map(row => [row.id, row]))
    const { changed, result } = edit(rows)
    const next = [...rows.values()]
    if (changed) {
      try {
        localStorage.setItem(localKey, JSON.stringify(next))
      }
      catch (error) {
        if (error instanceof DOMException && error.name === 'QuotaExceededError') {
          throw new Error('Espace de stockage insuffisant. Le carnet local n’a pas été modifié.', { cause: error })
        }
        throw error
      }
    }
    records.value = next
    return result
  }
  return navigator.locks ? navigator.locks.request(localKey, update) : update()
}

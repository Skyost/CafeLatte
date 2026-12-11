import { type PlannerItem, validateItem } from '#shared/planner'
import { entryDraftPrefix } from '~/composables/useEntryDraft'
import { clearDraftFiles, clearLocalDocuments } from '~/utils/lesson-files'
import { hasLocalNotebook, mode, ticket } from './state'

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

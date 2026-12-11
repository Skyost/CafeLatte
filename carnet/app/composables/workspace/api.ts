import { ApiError, isJournalBusy, readApiResponse } from '~/utils/api-response'
import { clearNotebookCache, lastOwnerKey } from './storage'
import { clear, email, erasedNotice, error, mode, pending, ticket } from './state'

/** Extract the school portal when a provider session must be renewed. */
export function teacherReconnectPortal(error: unknown) {
  return error instanceof ApiError && error.code === 'teacher_login_required' ? error.portal : undefined
}

/**
 * Call the notebook API for the open account. A Blob body is sent as is. With `binary`, a successful
 * answer is returned as a Blob. A deleted account or an expired session closes the notebook.
 */
export async function api<T>(path: string, method = 'GET', body?: unknown, binary = false): Promise<T> {
  const requestGeneration = ticket.generation
  const raw = body instanceof Blob
  const request = fetch('/api/' + path, {
    method,
    credentials: 'same-origin',
    cache: 'no-store',
    headers: {
      ...(method !== 'GET' && { 'Content-Type': raw ? 'application/octet-stream' : 'application/json' }),
      ...(binary && { Accept: 'application/octet-stream' }),
      ...(email.value && { 'X-Cafe-Account': email.value })
    },
    ...(method !== 'GET' && { body: raw ? body : JSON.stringify(body ?? {}) })
  })
  try {
    return await readApiResponse<T>(request, binary)
  }
  catch (error) {
    if (requestGeneration === ticket.generation && error instanceof ApiError && error.status === 410 && error.code === 'account_deleted') {
      const owner = email.value || localStorage.getItem(lastOwnerKey)
      if (owner) {
        await clearNotebookCache(owner)
      }
      erasedNotice.value = 'Votre compte a été supprimé.'
      clear()
    }
    if (requestGeneration === ticket.generation && mode.value === 'account' && error instanceof ApiError
      && error.status === 401 && !path.startsWith('auth/verify')) {
      clear()
    }
    throw error
  }
}

/** Run a command the interface waits for, and show its error unless PRONOTE is only busy. */
export async function action<T>(work: () => Promise<T>) {
  pending.value++
  error.value = undefined
  try {
    return await work()
  }
  catch (e) {
    if (!isJournalBusy(e)) {
      error.value = e
    }
    throw e
  }
  finally {
    pending.value--
  }
}

/** An inline message already explains this request; keep unrelated workspace errors visible. */
export function acknowledgeError(issue: unknown) {
  if (error.value === issue) {
    error.value = undefined
  }
}

import { clearEventClipboard } from '~/utils/event-clipboard'
import { sourceUuid } from '#shared/source-uuid'
import { archiveFiles, type NotebookArchive } from '#shared/notebook-archive'
import { addLessonFile, clearDraftFiles, clearLocalDocuments, readLessonFile } from '~/utils/lesson-files'
import { computed, ref, shallowRef } from 'vue'
import { ApiError, isJournalBusy, readApiResponse } from '~/utils/api-response'
import { errorText } from '~/utils/planner'
import type { JournalConflict } from '../../shared/journal'
import type { JournalReply } from '~/utils/journal-publication'
import { type ItemData, type PlannerItem, validateItem } from '#shared/planner'
import { lessonTypeKey, visibilitySchool, visibleNotebookItems } from '#shared/lesson-visibility'

export type { ItemData, PlannerItem } from '#shared/planner'

const localKey = 'cafe-latte.local.v1'
const localCreatedKey = 'cafe-latte.local.created'
const lastOwnerKey = 'cafe-latte.session.owner'
const accountIdKey = (owner: string) => 'cafe-latte.account:' + owner
const preferenceKey = 'cafe-latte.mode'
const mode = ref<'loading' | 'unavailable' | 'signed-out' | 'local' | 'account'>('loading')
const hasLocalNotebook = ref<boolean>()
const email = ref('')
const erasedNotice = ref('')
const records = ref<PlannerItem[]>([])
const timetableLoaded = ref(false)
const items = computed(() => visibleNotebookItems(records.value))
const feedConnected = ref(false)
const schoolCalendar = ref(false)
const journalState = ref<{
  status: string
  pulled: number
  pushed: number
  pending: number
  pendingItems?: string[]
  conflicts: number
}>()
const conflicts = ref<JournalConflict[]>([])
let journalQueue: Promise<void> = Promise.resolve()
let lastJournal = 0
const pending = ref(0)
const busy = computed(() => pending.value > 0)
const error = shallowRef<unknown>()
const syncError = shallowRef<unknown>()
const currentError = computed(() => error.value ?? syncError.value)
const displayError = computed(() => currentError.value ? errorText(currentError.value) : '')
const connectionLost = computed(() => currentError.value instanceof ApiError && currentError.value.code === 'connection')
let initialized = false
let generation = 0
let refreshId = 0
let itemCursor = 0
let lastFeed = 0

type LessonRead = JournalReply & { item?: PlannerItem, categoryState?: string }
const lessonReads = new Map<string, Promise<LessonRead>>()
let lastLessonRead: { id: string, at: number } | undefined

/** Share an ongoing PRONOTE read between the agenda, the board and the lesson editor. */
function readLesson(id: string): Promise<LessonRead> {
  const running = lessonReads.get(id)
  if (running) return running
  const { check } = notebookSession()
  const request = api<LessonRead>('integrations/teacher', 'POST', { action: 'read', itemId: id, preferCalendar: true })
    .then((result) => {
      check()
      if (result.item) adoptItem(result.item)
      lastLessonRead = { id, at: Date.now() }
      return result
    })
    .finally(() => {
      if (lessonReads.get(id) === request) lessonReads.delete(id)
    })
  lessonReads.set(id, request)
  return request
}

/** Reopening a preview shortly after reading this lesson can use the copy already in the notebook. */
async function previewLesson(id: string) {
  if (lastLessonRead?.id !== id || Date.now() - lastLessonRead.at >= 3 * 60_000) await readLesson(id)
}

/** Extract the school portal when a provider session must be renewed. */
export function teacherReconnectPortal(error: unknown) {
  return error instanceof ApiError && error.code === 'teacher_login_required' ? error.portal : undefined
}
// A Blob body is sent as is. With `binary`, a successful answer is returned as a Blob.
async function api<T>(path: string, method = 'GET', body?: unknown, binary = false): Promise<T> {
  const requestGeneration = generation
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
    if (requestGeneration === generation && error instanceof ApiError && error.status === 410 && error.code === 'account_deleted') {
      const owner = email.value || localStorage.getItem(lastOwnerKey)
      if (owner) await clearNotebookCache(owner)
      erasedNotice.value = 'Votre compte a été supprimé.'
      clear()
    }
    if (requestGeneration === generation && mode.value === 'account' && error instanceof ApiError
      && error.status === 401 && !path.startsWith('auth/verify')) clear()
    throw error
  }
}
async function action<T>(work: () => Promise<T>) {
  pending.value++
  error.value = undefined
  try {
    return await work()
  }
  catch (e) {
    if (!isJournalBusy(e)) error.value = e
    throw e
  }
  finally {
    pending.value--
  }
}
/** An inline message already explains this request; keep unrelated workspace errors visible. */
function acknowledgeError(issue: unknown) {
  if (error.value === issue) error.value = undefined
}
function clear() {
  ++generation
  lessonReads.clear()
  lastLessonRead = undefined
  ++refreshId
  itemCursor = 0
  timetableLoaded.value = false
  syncError.value = undefined
  clearEventClipboard()
  mode.value = 'signed-out'
  records.value = []
  email.value = ''
  feedConnected.value = false
  schoolCalendar.value = false
  lastFeed = 0
  lastJournal = 0
  journalState.value = undefined
  conflicts.value = []
}
function localRows(): PlannerItem[] {
  const value: unknown = JSON.parse(localStorage.getItem(localKey) || '[]')
  if (!Array.isArray(value) || value.some(x => !x?.id || !x.revision || validateItem(x.data)))
    throw new Error('Impossible de lire l’agenda de ce navigateur.')
  return value
}
function loadLocal() {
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
async function loadRemote() {
  const ticket = ++refreshId
  const account = generation
  let more: boolean
  do {
    const page = await api<{ items: PlannerItem[], cursor?: number, reset?: boolean, more?: boolean }>('items?after=' + itemCursor)
    if (account !== generation || ticket !== refreshId) return
    const rows = new Map((page.reset ? [] : records.value).map(i => [i.id, i]))
    for (const item of page.items) {
      if ((rows.get(item.id)?.revision ?? 0) <= item.revision) rows.set(item.id, item)
    }
    records.value = [...rows.values()]
    itemCursor = page.cursor ?? 0
    more = page.more === true
  } while (more)
  timetableLoaded.value = true
}
async function account(address: string, id?: string) {
  erasedNotice.value = ''
  if (id) {
    const previous = localStorage.getItem(accountIdKey(address))
    if (previous && previous !== id) await clearNotebookCache(address)
    localStorage.setItem(accountIdKey(address), id)
  }
  localStorage.setItem(lastOwnerKey, address)
  clear()
  mode.value = 'account'
  email.value = address
  localStorage.removeItem(preferenceKey)
  const revision = generation
  const [, feed] = await Promise.all([
    loadRemote(),
    api<{ connected: boolean, linkedSchool: boolean, lastRefresh: number }>('integrations/pronote')
  ])
  if (revision !== generation) return
  feedConnected.value = feed.connected
  schoolCalendar.value = feed.linkedSchool
  lastFeed = feed.lastRefresh
  backgroundSync()
}
async function loadJournalState(session: number) {
  const state = await api<NonNullable<typeof journalState.value>>('integrations/journal/sync', 'POST')
  if (session !== generation) return
  const result = state.conflicts
    ? await api<{ conflicts: JournalConflict[] }>('integrations/journal/conflicts')
    : { conflicts: [] }
  if (session !== generation) return
  journalState.value = state
  conflicts.value = result.conflicts
  await loadRemote()
}

/** Automatic sync uses saved observations. Only an explicit refresh rereads flagged lessons from PRONOTE. */
function syncJournalNow(verify = false, portal?: string) {
  const session = generation
  const work = journalQueue
    .catch(() => {})
    .then(async () => {
      if (session !== generation || mode.value !== 'account') return
      lastJournal = Date.now()
      await loadJournalState(session)
      if (!verify || session !== generation) return
      const flagged = new Set([...(journalState.value?.pendingItems || []), ...conflicts.value.map(c => c.itemId)])
      const lessons = records.value.filter(item => flagged.has(item.id) && !item.deleted && (!portal || item.data.schoolPortal === portal))
      if (!lessons.length) return
      const incomplete = new Set<string>()
      try {
        for (const lesson of lessons) {
          if (session !== generation) return
          try {
            const reply = await api<JournalReply>('integrations/teacher', 'POST', { action: 'read', itemId: lesson.id, nativeOnly: true })
            if (reply.provider !== 'device' || reply.journalMissing || Object.values(reply.fields).some(field => field.state === 'unavailable'))
              incomplete.add(lesson.id)
          }
          catch (error) {
            if (!(error instanceof ApiError && (error.code === 'journal_unreadable' || error.status === 404))) throw error
            incomplete.add(lesson.id)
          }
        }
      }
      finally {
        // Earlier reads can already have resolved differences, even if a later lesson was inaccessible.
        if (session === generation) await loadJournalState(session)
      }
      if (session === generation && (journalState.value?.pendingItems?.some(id => incomplete.has(id)) || conflicts.value.some(c => incomplete.has(c.itemId))))
        throw new Error('PRONOTE n’a pas permis de vérifier toutes les rubriques des séances signalées.')
    })
  journalQueue = work
  return work
}
function resolveConflict(conflict: Pick<JournalConflict, 'itemId' | 'revision' | 'remoteVersion'>, choice: 'local' | 'remote') {
  return action(async () => {
    await api('integrations/journal/resolve', 'POST', {
      itemId: conflict.itemId,
      revision: conflict.revision,
      remoteVersion: conflict.remoteVersion,
      choice
    })
    await syncJournalNow()
  })
}
let backgroundSession: number | undefined
async function backgroundSync() {
  const session = generation
  if (mode.value !== 'account' || document.hidden || backgroundSession === session) return
  backgroundSession = session
  let syncIssue: unknown
  function report(errorCaught: unknown) {
    if (session !== generation) return
    if (isJournalBusy(errorCaught) || (errorCaught instanceof ApiError && errorCaught.status === 402)) return
    syncIssue = errorCaught
  }
  try {
    if (feedConnected.value && Date.now() - lastFeed >= 15 * 60_000) {
      await refreshFeedNow(false).catch(report)
    }
    if (session === generation && Date.now() - lastJournal >= 60_000) {
      await syncJournalNow().catch(report)
      if (session === generation) syncError.value = syncIssue
    }
    else if (session === generation && syncIssue) syncError.value = syncIssue
  }
  finally {
    if (backgroundSession === session) backgroundSession = undefined
  }
}
async function init() {
  function detectLocalNotebook() {
    // Older notebooks can have saved entries without a creation marker.
    hasLocalNotebook.value = localCreatedKey in localStorage || localKey in localStorage
  }
  detectLocalNotebook()
  window.addEventListener('storage', (e) => {
    if (e.storageArea === localStorage && (e.key === localCreatedKey || e.key === localKey || e.key === null))
      detectLocalNotebook()
    if ((mode.value === 'local' && e.key === localCreatedKey && e.newValue === null)
      || (mode.value === 'account' && e.key === accountIdKey(email.value) && e.newValue === null)) clear()
    if (mode.value === 'local' && e.key === localKey)
      void action(async () => {
        records.value = localRows()
      }).catch(() => {})
  })
  document.addEventListener('visibilitychange', backgroundSync)
  window.addEventListener('online', backgroundSync)
  window.setInterval(backgroundSync, 60_000)
  await restoreSession()
}
/** Retry the initial session check without attaching another set of listeners. */
async function restoreSession() {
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
    if (e instanceof ApiError && (e.status === 401 || e.code === 'account_deleted')) clear()
    else {
      mode.value = 'unavailable'
      error.value = e
    }
  }
}
/** Verify connectivity with a read; a failed save or publication must not be replayed here. */
function checkConnection() {
  return action(async () => {
    await loadRemote()
    syncError.value = undefined
  })
}
function requestCode(address: string, challengeToken?: string) {
  return action(() => api('auth/request', 'POST', { email: address, challengeToken }))
}
function verifyCode(address: string, code: string, rememberMe: boolean) {
  return action(async () => {
    const result = await api<{ email: string, accountId?: string }>('auth/verify', 'POST', { email: address, code, rememberMe })
    await account(result.email, result.accountId)
  })
}
function logout() {
  return action(async () => {
    if (mode.value === 'account') {
      const prefix = entryDraftPrefix(email.value)
      await api('auth/logout', 'POST')
      await clearDraftFiles(prefix).catch(() => {})
      for (const key of Object.keys(localStorage)) {
        if (key.startsWith(prefix)) localStorage.removeItem(key)
      }
    }
    localStorage.removeItem(lastOwnerKey)
    localStorage.removeItem(preferenceKey)
    clear()
  })
}
/** Remove private drafts, files and the identity of this notebook only. */
async function clearNotebookCache(owner: string) {
  const prefix = entryDraftPrefix(owner)
  await clearDraftFiles(prefix)
  for (const key of Object.keys(localStorage)) {
    if (key.startsWith(prefix)) localStorage.removeItem(key)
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
    if (localStorage.getItem(lastOwnerKey) === owner) localStorage.removeItem(lastOwnerKey)
  }
}

/** Erase the notebook shown by the confirmation dialog, preserving other notebooks on this browser. */
function eraseNotebook(owner: string) {
  return action(async () => {
    const { local, check } = notebookSession()
    if (owner !== (local ? 'local' : email.value)) throw Error('Le carnet ouvert a changé.')
    const erase = async () => {
      check()
      if (!local) await api('auth/account', 'DELETE', { confirmEmail: owner })
      await clearNotebookCache(owner)
      erasedNotice.value = local ? 'Votre carnet local a été supprimé.' : 'Votre compte a été supprimé.'
      localStorage.removeItem(preferenceKey)
      clear()
    }
    await (local && navigator.locks ? navigator.locks.request(localKey, erase) : erase())
  })
}
function refresh() {
  return action(async () => {
    if (mode.value === 'local') records.value = localRows()
    else if (mode.value === 'account') {
      await loadRemote()
      await syncJournalNow()
      syncError.value = undefined
    }
  })
}
async function mutate(data: ItemData, id: string, base: number, deleted = false) {
  const message = validateItem(data)
  if (message) throw new Error(message)
  const session = generation
  if (mode.value === 'local') {
    const update = () => {
      if (session !== generation || !localStorage.getItem(localCreatedKey)) throw new Error('L’espace de travail a changé.')
      const rows = localRows()
      const index = rows.findIndex(x => x.id === id)
      if ((rows[index]?.revision || 0) !== base)
        throw new Error('Cette fiche a changé dans un autre onglet. Actualisez votre agenda.')
      const item = {
        id,
        data,
        deleted,
        revision: base + 1
      }
      if (index < 0) rows.push(item)
      else rows[index] = item
      localStorage.setItem(localKey, JSON.stringify(rows))
      records.value = rows
      return item
    }
    if (navigator.locks) return navigator.locks.request(localKey, update)
    return update()
  }
  if (mode.value !== 'account') throw new Error('Ouvrez un espace pour enregistrer une fiche.')
  let item: PlannerItem
  try {
    ;({ item } = await api<{ item: PlannerItem }>('items/' + encodeURIComponent(id), 'PUT', {
      baseRevision: base,
      deleted,
      data
    }))
  }
  catch (e) {
    if (e instanceof ApiError && e.status === 409) await loadRemote()
    throw e
  }
  if (session === generation) {
    // Keep the last fully applied page. Other devices may have written since that cursor.
    ++refreshId
    const current = records.value.find(x => x.id === id)
    if (!current || current.revision < item.revision)
      records.value = [...records.value.filter(x => x.id !== id), item]
  }
  return item
}
/** Keep a newer copy of an entry returned by the server, such as a lesson just read from PRONOTE. */
function adoptItem(item: PlannerItem) {
  if (mode.value !== 'account') return
  // Delta pages already merge by revision. Keep their cursor and the order of simultaneous lessons.
  const index = records.value.findIndex(row => row.id === item.id)
  if (index < 0) records.value.push(item)
  else if (records.value[index]!.revision < item.revision) records.value[index] = item
}
/** A deferred background exchange will be retried; surface failures that require attention. */
function syncAfterSave(saved: string) {
  const session = generation
  void syncJournalNow().catch((issue) => {
    if (session === generation && !isJournalBusy(issue)) syncError.value = new Error(saved + ' ' + errorText(issue))
  })
}
function save(data: ItemData, id: string, base?: number) {
  return action(async () => {
    const item = await mutate(data, id, base ?? records.value.find(x => x.id === id)?.revision ?? 0)
    if (mode.value === 'account' && data.kind === 'lesson') syncAfterSave('Séance enregistrée.')
    return item
  })
}
/** Update a private checklist against the current revision, without exchanging the lesson journal. */
function setPreparationDone(itemId: string, todoId: string, done: boolean) {
  return action(async () => {
    const item = records.value.find(row => row.id === itemId && !row.deleted)
    const todos = item?.data.todos
    const todo = todos?.find(entry => entry.id === todoId)
    if (!item || !todos || !todo) throw new Error('Cette tâche ne figure plus dans la séance.')
    if (todo.done === done) return
    await mutate({ ...item.data, todos: todos.map(entry => entry === todo ? { ...entry, done } : entry) }, itemId, item.revision)
  })
}
/** Sync one rule for this title and school, including future occurrences, independently of the journal. */
async function setLessonTypeHidden(lesson: ItemData, hidden: boolean) {
  const ticket = generation
  const id = await sourceUuid('lesson-visibility:' + lessonTypeKey(lesson))
  if (ticket !== generation) throw Error('Le carnet ouvert a changé.')
  const previous = records.value.find(row => row.id === id)
  if (Boolean(previous && !previous.deleted) === hidden) return
  if (hidden) await save({ kind: 'lessonVisibility', title: lesson.title, visibilitySchool: visibilitySchool(lesson) }, id, previous?.revision ?? 0)
  else await remove(id, previous!.revision)
}
/** Save several new or changed entries, then exchange with PRONOTE once for the whole set. */
function saveMany(entries: { id: string, data: ItemData }[]) {
  return action(async () => {
    const stored: PlannerItem[] = []
    for (const { id, data } of entries)
      stored.push(await mutate(data, id, records.value.find(x => x.id === id)?.revision ?? 0))
    if (mode.value === 'account' && entries.some(({ data }) => data.kind === 'lesson')) syncAfterSave('Séances enregistrées.')
    return stored
  })
}
function remove(id: string, base?: number) {
  return action(async () => {
    const old = records.value.find(x => x.id === id)
    if (old) await mutate(old.data, id, base ?? old.revision, true)
  })
}
/** Bring back an entry deleted from this notebook, as long as no other device changed it since. */
function undoRemove(id: string) {
  return action(async () => {
    const old = records.value.find(x => x.id === id)
    if (!old?.deleted) throw new Error('Cet élément n’est plus disponible.')
    await mutate(old.data, id, old.revision, false)
  })
}
function importCalendar(file: File) {
  return action(async () => {
    const session = generation
    const { readCalendar, matchCalendar, mergeLesson, calendarLimit } = await import('#shared/calendar')
    if (file.size > calendarLimit) throw new Error('Ce calendrier dépasse 1,5 Mo.')
    if (mode.value === 'account') {
      const { changed } = await api<{ changed: number }>('items/import', 'POST', { calendar: await file.text() })
      if (session === generation) await loadRemote()
      return changed
    }
    const lessons = matchCalendar(await readCalendar(await file.text()), records.value)
    let changed = 0
    for (const lesson of lessons) {
      if (session !== generation) throw new Error('L’espace de travail a changé.')
      const old = records.value.find(x => x.id === lesson.id)
      if (old?.deleted || (!old && lesson.data.sourceCalendarKind === 'excluded')) continue
      const data = mergeLesson(old?.data, lesson.data)
      if (JSON.stringify(data) === JSON.stringify(old?.data)) continue
      await mutate(data, lesson.id, old?.revision || 0)
      changed++
    }
    return changed
  })
}
function connectFeed(url: string) {
  return action(async () => {
    const session = generation
    const { changed } = await api<{ changed: number }>('integrations/pronote', 'POST', { url })
    if (session === generation) {
      feedConnected.value = true
      lastFeed = Date.now()
      await loadRemote()
    }
    return changed
  })
}
async function refreshFeedNow(force: boolean, portal?: string) {
  const session = generation
  const { changed } = await api<{ changed: number }>('integrations/pronote/refresh', 'POST', { force, portal })
  if (session === generation) {
    lastFeed = Date.now()
    if (force) await syncJournalNow(true, portal)
    else await loadRemote()
  }
  return changed
}
function refreshFeed(force = false, portal?: string) {
  return action(() => refreshFeedNow(force, portal))
}
function disconnectFeed() {
  return action(async () => {
    const session = generation
    await api('integrations/pronote', 'DELETE')
    if (session === generation) feedConnected.value = false
  })
}
/** Bind every asynchronous step to the notebook that initiated the transfer. */
function notebookSession() {
  const ticket = generation
  const local = mode.value === 'local'
  function check() {
    if (ticket !== generation || (local ? !localStorage.getItem(localCreatedKey) : mode.value !== 'account')) throw Error('Le carnet ouvert a changé.')
  }
  check()
  return { local, check }
}
async function exportNotebook() {
  const { local, check } = notebookSession()
  const rows = local ? localRows() : (await api<{ items: PlannerItem[] }>('items')).items
  const { createArchive } = await import('~/utils/notebook-archive')
  const result = await createArchive(rows, (id) => {
    check()
    return readLessonFile(id, local, api)
  })
  check()
  return result
}
/**
 * Merge an archive into the notebook selected at the start of the operation.
 * Restore attachment bytes before their referencing items. Existing active
 * items win, and annual-reset tombstones prevent old lessons from returning.
 * Remote pages commit independently, so retrying can complete a partial restore.
 */
async function restoreNotebook(archive: NotebookArchive) {
  const { local, check } = notebookSession()
  const { decodeArchiveFile } = await import('~/utils/notebook-archive')
  const rows = local ? localRows() : (await api<{ items: PlannerItem[] }>('items')).items
  const active = new Set(rows.filter(i => !i.deleted).map(i => i.id))
  const cleared = new Set(rows.filter(i => i.deleted && i.data.annualReset === true).map(i => i.id))
  const missing = archive.items.filter(i => !active.has(i.id) && !cleared.has(i.id))
  let erased = archive.items.filter(i => cleared.has(i.id)).length
  for (const id of archiveFiles(missing)) {
    check()
    const bytes = decodeArchiveFile(archive.files[id]!)
    const uploaded = await addLessonFile(new File([bytes], id), local, api)
    if (uploaded.fileId !== id) throw Error('Le transfert d’une pièce jointe a échoué.')
  }
  check()
  if (local) {
    const merge = () => {
      check()
      const current = new Map(localRows().map(item => [item.id, item]))
      let restored = 0
      for (const { id, data } of missing) {
        const old = current.get(id)
        if (old && !old.deleted) continue
        if (old?.data.annualReset === true) {
          erased++
          continue
        }
        current.set(id, { id, revision: (old?.revision ?? 0) + 1, deleted: false, data })
        restored++
      }
      const result = [...current.values()]
      localStorage.setItem(localKey, JSON.stringify(result))
      records.value = result
      return { restored, erased }
    }
    return navigator.locks ? navigator.locks.request(localKey, merge) : merge()
  }
  let restored = 0, size = 0
  let batch: NotebookArchive['items'] = []
  const encoder = new TextEncoder()
  async function send() {
    check()
    const result = await api<{ restored: number, erased?: number }>('items/restore', 'POST', { items: batch })
    restored += result.restored
    erased += result.erased ?? 0
    batch = []
    size = 0
  }
  try {
    for (const item of missing) {
      const bytes = encoder.encode(JSON.stringify(item)).length + 1
      if (batch.length && (batch.length >= 100 || size + bytes > 256 * 1024)) await send()
      batch.push(item)
      size += bytes
    }
    if (batch.length) await send()
  }
  finally {
    if (mode.value === 'account') {
      check()
      await loadRemote()
    }
  }
  return { restored, erased }
}

/**
 * Return the browser’s shared notebook state and commands. Initialization is
 * scheduled once after Nuxt is ready. Multiple views observe the same records,
 * session, pending operations and connection state.
 *
 * Use the returned commands for writes. They select local storage or the
 * authenticated API according to the active notebook and handle revision checks.
 */
export function useWorkspace() {
  if (import.meta.client && !initialized) {
    initialized = true
    onNuxtReady(() => {
      void init().catch(() => {
        clear()
        error.value = new Error('Stockage du navigateur indisponible.')
      })
    })
  }
  return {
    accountRequest: api,
    readLesson,
    previewLesson,
    notebookSession,
    reloadItems: loadRemote,
    timetableLoaded,
    restoreSession,
    email,
    mode,
    hasLocalNotebook,
    erasedNotice,
    items,
    busy,
    error: displayError,
    acknowledgeError,
    connectionLost,
    checkConnection,
    journalState,
    conflicts,
    resolveConflict,
    syncJournal: () => action(syncJournalNow),
    verifyJournal: () => action(() => syncJournalNow(true)),
    feedConnected,
    schoolCalendar,
    requestCode,
    verifyCode,
    openLocal: () => action(async () => loadLocal()),
    logout,
    eraseNotebook,
    refresh,
    save,
    linkCourse: (lesson: PlannerItem, courseId?: string) =>
      action(() => mutate({ ...lesson.data, courseId }, lesson.id, lesson.revision)),
    setPreparationDone,
    setLessonTypeHidden,
    saveMany,
    remove,
    undoRemove,
    exportNotebook,
    restoreNotebook,
    importCalendar,
    connectFeed,
    refreshFeed,
    disconnectFeed
  }
}

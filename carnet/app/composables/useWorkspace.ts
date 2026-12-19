import { action, acknowledgeError, api } from './workspace/api'
import { connectFeed, disconnectFeed, refreshFeed } from './workspace/feed'
import { linkCourse, remove, save, saveSeries, setLessonTypeHidden, setPreparationDone, undoRemove } from './workspace/items'
import { previewLesson, readLesson, resolveAllConflicts, resolveConflict, syncJournalNow } from './workspace/journal'
import { loadRemote } from './workspace/remote'
import { checkConnection, eraseNotebook, init, loadLocal, logout, refresh, requestCode, restoreSession, verifyCode } from './workspace/session'
import {
  busy,
  clear,
  conflicts,
  connectionLost,
  displayError,
  email,
  erasedNotice,
  error,
  feedConnected,
  hasLocalNotebook,
  items,
  journalState,
  mode,
  schoolCalendar,
  timetableLoaded
} from './workspace/state'
import { notebookSession } from './workspace/storage'
import { exportNotebook, importCalendar, restoreNotebook } from './workspace/transfer'

export type { ItemData, PlannerItem } from '#shared/planner'
export { teacherReconnectPortal } from './workspace/api'

let initialized = false

/**
 * Return the browser’s shared notebook state and commands. Initialization is
 * scheduled once after Nuxt is ready. Multiple views observe the same records,
 * session, pending operations and connection state.
 *
 * Use the returned commands for writes. They select local storage or the
 * authenticated API according to the active notebook and handle revision checks.
 * The modules of `./workspace` hold the session, the API transport, the entries,
 * the lesson journal, the calendar feed and the archive transfers.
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
    resolveAllConflicts,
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
    linkCourse,
    setPreparationDone,
    setLessonTypeHidden,
    saveSeries,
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

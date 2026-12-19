import type { JournalConflict } from '#shared/journal'
import type { PlannerItem } from '#shared/planner'
import { needsJournalReview } from '#shared/pronote-calendar'
import { ApiError, isJournalBusy } from '~/utils/api-response'
import type { JournalReply } from '~/utils/journal-publication'
import { errorText } from '~/utils/planner'
import { action, api } from './api'
import { adoptItem, loadRemote } from './remote'
import { conflicts, journalState, mode, onClear, records, ticket, syncError } from './state'
import { notebookSession } from './storage'

type LessonRead = JournalReply & { item?: PlannerItem, categoryState?: string }
const lessonReads = new Map<string, Promise<LessonRead>>()
let lastLessonRead: { id: string, at: number } | undefined
let journalQueue: Promise<unknown> = Promise.resolve()
let lastJournal = 0
onClear(() => {
  lessonReads.clear()
  lastLessonRead = undefined
  lastJournal = 0
})

/** Whether the background exchange with the lesson journal is due again. */
export const journalStale = () => Date.now() - lastJournal >= 60_000

/** Share an ongoing PRONOTE read between the agenda, the board and the lesson editor. */
export function readLesson(id: string): Promise<LessonRead> {
  const running = lessonReads.get(id)
  if (running) {
    return running
  }
  const { check } = notebookSession()
  const request = api<LessonRead>('integrations/teacher', 'POST', { action: 'read', itemId: id, preferCalendar: true })
    .then((result) => {
      check()
      if (result.item) {
        adoptItem(result.item)
      }
      lastLessonRead = { id, at: Date.now() }
      return result
    })
    .finally(() => {
      if (lessonReads.get(id) === request) {
        lessonReads.delete(id)
      }
    })
  lessonReads.set(id, request)
  return request
}

/** Reopening a preview shortly after reading this lesson can use the copy already in the notebook. */
export async function previewLesson(id: string) {
  if (lastLessonRead?.id !== id || Date.now() - lastLessonRead.at >= 3 * 60_000) {
    await readLesson(id)
  }
}

async function loadJournalState(generation: number) {
  const state = await api<NonNullable<typeof journalState.value>>('integrations/journal/sync', 'POST')
  if (generation !== ticket.generation) {
    return
  }
  const result = state.conflicts
    ? await api<{ conflicts: JournalConflict[], version?: string }>('integrations/journal/conflicts')
    : { conflicts: [], version: undefined }
  if (generation !== ticket.generation) {
    return
  }
  journalState.value = { ...state, conflictsVersion: result.version }
  conflicts.value = result.conflicts
  await loadRemote()
}

/** Include changed calendar content without counting it as a draft or reading every journal from PRONOTE. */
function flaggedLessons() {
  const flagged = new Set([...(journalState.value?.pendingItems || []), ...conflicts.value.map(c => c.itemId)])
  for (const { id, data, deleted } of records.value) {
    if (!deleted && needsJournalReview(data)) {
      flagged.add(id)
    }
  }
  return flagged
}

/** Automatic sync uses saved observations. Only an explicit refresh rereads flagged lessons from PRONOTE. */
export function syncJournalNow(verify = false, portal?: string) {
  const generation = ticket.generation
  const work = journalQueue
    .catch(() => {})
    .then(async () => {
      if (generation !== ticket.generation || mode.value !== 'account') {
        return
      }
      lastJournal = Date.now()
      await loadJournalState(generation)
      if (!verify || generation !== ticket.generation) {
        return
      }
      const flagged = flaggedLessons()
      const lessons = records.value.filter(item => flagged.has(item.id) && !item.deleted && (!portal || item.data.schoolPortal === portal))
      if (!lessons.length) {
        return
      }
      const incomplete = new Set<string>()
      try {
        for (const lesson of lessons) {
          if (generation !== ticket.generation) {
            return
          }
          try {
            const reply = await api<JournalReply>('integrations/teacher', 'POST', { action: 'read', itemId: lesson.id, nativeOnly: true })
            if (reply.provider !== 'device' || reply.journalMissing || Object.values(reply.fields).some(field => field.state === 'unavailable')) {
              incomplete.add(lesson.id)
            }
          }
          catch (error) {
            if (!(error instanceof ApiError && (error.code === 'journal_unreadable' || error.status === 404))) {
              throw error
            }
            incomplete.add(lesson.id)
          }
        }
      }
      finally {
        // Earlier reads can already have resolved differences, even if a later lesson was inaccessible.
        if (generation === ticket.generation) {
          await loadJournalState(generation)
        }
      }
      if (generation !== ticket.generation) {
        return
      }
      const remaining = flaggedLessons()
      const unread = lessons.filter(item => incomplete.has(item.id) && remaining.has(item.id))
      if (unread.length === 1) {
        const { title, start } = unread[0]!.data
        const date = start ? ' du ' + new Date(start).toLocaleString('fr-FR', { dateStyle: 'short', timeStyle: 'short' }) : ''
        return 'Le cahier de « ' + title + ' »' + date + ' reste à vérifier.'
      }
      if (unread.length) {
        return 'Les cahiers de ' + unread.length + ' séances restent à vérifier.'
      }
    })
  journalQueue = work
  return work
}

/** Local and remote only resolve conflicts. Restore also discards pending edits shown in the comparison. */
export function resolveConflict(conflict: Pick<JournalConflict, 'itemId' | 'revision' | 'remoteVersion'>, choice: 'local' | 'remote' | 'restore') {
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

/** Submit the reviewed version once. A changed list requires another explicit choice. */
export function resolveAllConflicts(version: string, choice: 'local' | 'remote') {
  return action(async () => {
    try {
      await api('integrations/journal/resolve-all', 'POST', { version, choice })
    }
    catch (error) {
      if (error instanceof ApiError && error.status === 409 && !isJournalBusy(error)) {
        await syncJournalNow()
      }
      throw error
    }
    await syncJournalNow()
  })
}

/** A deferred background exchange will be retried; surface failures that require attention. */
export function syncAfterSave(saved: string) {
  const generation = ticket.generation
  void syncJournalNow().catch((issue) => {
    if (generation === ticket.generation && !isJournalBusy(issue)) {
      syncError.value = new Error(saved + ' ' + errorText(issue))
    }
  })
}

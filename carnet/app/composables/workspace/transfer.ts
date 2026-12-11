import { archiveFiles, type NotebookArchive } from '#shared/notebook-archive'
import type { PlannerItem } from '#shared/planner'
import { addLessonFile, readLessonFile } from '~/utils/lesson-files'
import { action, api } from './api'
import { mutate } from './items'
import { loadRemote } from './remote'
import { mode, records, ticket } from './state'
import { localKey, localRows, notebookSession } from './storage'

/** Gather every entry and attachment of the open notebook into an archive. */
export async function exportNotebook() {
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
export async function restoreNotebook(archive: NotebookArchive) {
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
    if (uploaded.fileId !== id) {
      throw Error('Le transfert d’une pièce jointe a échoué.')
    }
  }
  check()
  if (local) {
    const merge = () => {
      check()
      const current = new Map(localRows().map(item => [item.id, item]))
      let restored = 0
      for (const { id, data } of missing) {
        const old = current.get(id)
        if (old && !old.deleted) {
          continue
        }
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
      if (batch.length && (batch.length >= 100 || size + bytes > 256 * 1024)) {
        await send()
      }
      batch.push(item)
      size += bytes
    }
    if (batch.length) {
      await send()
    }
  }
  finally {
    if (mode.value === 'account') {
      check()
      await loadRemote()
    }
  }
  return { restored, erased }
}

/** Merge the lessons of an iCalendar file into the open notebook, and count the changed ones. */
export function importCalendar(file: File) {
  return action(async () => {
    const generation = ticket.generation
    const { readCalendar, matchCalendar, mergeLesson, calendarLimit } = await import('#shared/calendar')
    if (file.size > calendarLimit) {
      throw new Error('Ce calendrier dépasse 1,5 Mo.')
    }
    if (mode.value === 'account') {
      const { changed } = await api<{ changed: number }>('items/import', 'POST', { calendar: await file.text() })
      if (generation === ticket.generation) {
        await loadRemote()
      }
      return changed
    }
    const lessons = matchCalendar(await readCalendar(await file.text()), records.value)
    let changed = 0
    for (const lesson of lessons) {
      if (generation !== ticket.generation) {
        throw new Error('L’espace de travail a changé.')
      }
      const old = records.value.find(x => x.id === lesson.id)
      if (old?.deleted || (!old && lesson.data.sourceCalendarKind === 'excluded')) {
        continue
      }
      const data = mergeLesson(old?.data, lesson.data)
      if (JSON.stringify(data) === JSON.stringify(old?.data)) {
        continue
      }
      await mutate(data, lesson.id, old?.revision || 0)
      changed++
    }
    return changed
  })
}

import { type ItemData, type PlannerItem, validateItem } from '#shared/planner'
import { sourceUuid } from '#shared/source-uuid'
import { lessonTypeKey, visibilitySchool } from '#shared/lesson-visibility'
import { planSeries, resumeSeries } from '~/utils/entry-series'
import { ApiError } from '~/utils/api-response'
import { action, api } from './api'
import { syncAfterSave } from './journal'
import { loadRemote } from './remote'
import { mode, records, ticket } from './state'
import { notebookSession, updateLocal } from './storage'

/** Write one entry against its base revision, in this browser or in the account. */
export async function mutate(data: ItemData, id: string, base: number, deleted = false) {
  const message = validateItem(data)
  if (message) {
    throw new Error(message)
  }
  const generation = ticket.generation
  if (mode.value === 'local') {
    return updateLocal((rows) => {
      if ((rows.get(id)?.revision ?? 0) !== base) {
        throw new Error('Cette fiche a changé dans un autre onglet. Actualisez votre agenda.')
      }
      const item = { id, data, deleted, revision: base + 1 }
      rows.set(id, item)
      return { changed: true, result: item }
    })
  }
  if (mode.value !== 'account') {
    throw new Error('Ouvrez un espace pour enregistrer une fiche.')
  }
  let item: PlannerItem
  try {
    ;({ item } = await api<{ item: PlannerItem }>('items/' + encodeURIComponent(id), 'PUT', {
      baseRevision: base,
      deleted,
      data
    }))
  }
  catch (e) {
    if (e instanceof ApiError && e.status === 409) {
      await loadRemote()
    }
    throw e
  }
  if (generation === ticket.generation) {
    // Keep the last fully applied page. Other devices may have written since that cursor.
    ++ticket.refresh
    const current = records.value.find(x => x.id === id)
    if (!current || current.revision < item.revision) {
      records.value = [...records.value.filter(x => x.id !== id), item]
    }
  }
  return item
}

const revisionOf = (id: string) => records.value.find(x => x.id === id)?.revision ?? 0

export function save(data: ItemData, id: string, base?: number) {
  return action(async () => {
    const item = await mutate(data, id, base ?? revisionOf(id))
    if (mode.value === 'account' && data.kind === 'lesson') {
      syncAfterSave('Séance enregistrée.')
    }
    return item
  })
}

/** Create one series. The same draft and occurrence always target the same record on retry. */
export function saveSeries(id: string, data: ItemData, repeats: ItemData[]) {
  return action(async () => {
    const { local, check } = notebookSession()
    const entries = await planSeries(id, data, repeats)
    check()
    if (local) {
      return updateLocal((rows) => {
        for (const entry of entries) {
          if (rows.has(entry.id)) {
            throw Error('Cette série a déjà été enregistrée dans ce carnet.')
          }
          rows.set(entry.id, { ...entry, revision: 1, deleted: false })
        }
        return { changed: true, result: rows.get(id)! }
      })
    }
    const first = await resumeSeries(entries, records.value, mutate, check)
    if (data.kind === 'lesson') {
      syncAfterSave('Séances enregistrées.')
    }
    return first
  })
}

/** Link a lesson of the agenda to a course of the library, or unlink it. */
export function linkCourse(lesson: PlannerItem, courseId?: string) {
  return action(() => mutate({ ...lesson.data, courseId }, lesson.id, lesson.revision))
}

/** Update a private checklist against the current revision, without exchanging the lesson journal. */
export function setPreparationDone(itemId: string, todoId: string, done: boolean) {
  return action(async () => {
    const item = records.value.find(row => row.id === itemId && !row.deleted)
    const todos = item?.data.todos
    const todo = todos?.find(entry => entry.id === todoId)
    if (!item || !todos || !todo) {
      throw new Error('Cette tâche ne figure plus dans la séance.')
    }
    if (todo.done === done) {
      return
    }
    await mutate({ ...item.data, todos: todos.map(entry => entry === todo ? { ...entry, done } : entry) }, itemId, item.revision)
  })
}

export function remove(id: string, base?: number) {
  return action(async () => {
    const old = records.value.find(x => x.id === id)
    if (old) {
      await mutate(old.data, id, base ?? old.revision, true)
    }
  })
}

/** Bring back an entry deleted from this notebook, as long as no other device changed it since. */
export function undoRemove(id: string) {
  return action(async () => {
    const old = records.value.find(x => x.id === id)
    if (!old?.deleted) {
      throw new Error('Cet élément n’est plus disponible.')
    }
    await mutate(old.data, id, old.revision, false)
  })
}

/** Sync one rule for this title and school, including future occurrences, independently of the journal. */
export async function setLessonTypeHidden(lesson: ItemData, hidden: boolean) {
  const opened = ticket.generation
  const id = await sourceUuid('lesson-visibility:' + lessonTypeKey(lesson))
  if (opened !== ticket.generation) {
    throw Error('Le carnet ouvert a changé.')
  }
  const previous = records.value.find(row => row.id === id)
  if (Boolean(previous && !previous.deleted) === hidden) {
    return
  }
  if (hidden) {
    await save({ kind: 'lessonVisibility', title: lesson.title, visibilitySchool: visibilitySchool(lesson) }, id, previous?.revision ?? 0)
  }
  else {
    await remove(id, previous!.revision)
  }
}

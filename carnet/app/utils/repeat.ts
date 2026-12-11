import type { ItemData } from '#shared/planner'
import { localInput } from '~/utils/planner'

/** Upper bound on the occurrences created at once, about one school year of weekly lessons. */
const repeatLimit = 52

/** Last day of the current school year, early July, as a date input value. */
export function defaultRepeatEnd(from: Date) {
  const year = from.getMonth() >= 6 ? from.getFullYear() + 1 : from.getFullYear()
  return year + '-07-04'
}

/**
 * Following occurrences of a new lesson or event, every given number of weeks until the chosen day.
 * The wall-clock time is kept across daylight saving changes. Content stays with the first occurrence.
 * The loop stops at the chosen day, so skipped weeks do not extend the series.
 */
export function repeatedEntries(
  base: Pick<ItemData, 'kind' | 'title'> & { start: string, end: string },
  weeks: number,
  until: string,
  /** Leave out the occurrences starting on these dates, such as school holidays. */
  skip?: (start: Date) => boolean
): ItemData[] {
  const first = new Date(base.start)
  const duration = Date.parse(base.end) - first.getTime()
  const last = new Date(until + 'T23:59:59')
  if (!(weeks > 0) || Number.isNaN(first.getTime()) || Number.isNaN(last.getTime()) || !(duration > 0)) {
    return []
  }
  const entries: ItemData[] = []
  for (let step = 1; entries.length < repeatLimit; step++) {
    const start = new Date(first)
    start.setDate(first.getDate() + step * weeks * 7)
    if (start > last) {
      break
    }
    if (skip?.(start)) {
      continue
    }
    entries.push({
      kind: base.kind,
      title: base.title.trim(),
      start: start.toISOString(),
      end: new Date(start.getTime() + duration).toISOString()
    })
  }
  return entries
}

/** Fields of an entry that make sense in a copy. School links, provider identities and completion are left out. */
export function copyOfEntry(data: ItemData): Partial<ItemData> {
  const copy: Partial<ItemData> = {
    kind: data.kind === 'council' ? 'meeting' : data.kind,
    title: data.title,
    group: data.group,
    location: data.location,
    start: data.start && localInput(data.start),
    end: data.end && localInput(data.end),
    reminderMinutes: data.reminderMinutes,
    content: data.content,
    todos: data.todos?.map(todo => ({ id: crypto.randomUUID(), text: todo.text, done: false }))
  }
  if (data.kind === 'lesson') {
    Object.assign(copy, {
      lessonTitle: data.lessonTitle,
      contentOps: data.contentOps,
      attachments: data.attachments,
      additionalContents: data.additionalContents?.map(({ id: _id, ...block }) => block),
      assignments: data.assignments?.map(({ id: _id, ...assignment }) => assignment)
    })
  }
  return JSON.parse(JSON.stringify(copy))
}

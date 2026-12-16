import { documentFor } from '#shared/lesson-document'
import { assignmentsOf, homeworkText } from '#shared/assignments'
import { hasPronoteTimetable, type ItemData } from '#shared/planner'
import { journalIsReadOnly } from '#shared/teacher-journal'
import { localInput } from '~/utils/planner'

export function isScheduled(kind: ItemData['kind']) {
  return ['lesson', 'meeting', 'council'].includes(kind)
}

/** Initialize the editable fields from a detached snapshot, both on opening and on a clean refresh. */
export function entryFields(data: Partial<ItemData>, initialKind: ItemData['kind'], day: Date) {
  const kind = data.kind ?? initialKind
  const scheduled = isScheduled(kind)
  const initialStart = new Date(day)
  initialStart.setHours(8, 0, 0, 0)
  return {
    kind,
    title: data.title ?? '',
    group: data.group ?? '',
    location: data.location ?? '',
    start: data.start ? localInput(data.start) : scheduled ? localInput(initialStart) : '',
    end: data.end ? localInput(data.end) : scheduled ? localInput(new Date(initialStart.getTime() + 3600000)) : '',
    courseId: data.courseId ?? '',
    primaryId: data.contentId,
    primaryCategory: data.plannedCategory,
    lessonTitle: data.lessonTitle ?? '',
    content: data.content ?? '',
    contentOps: documentFor(data),
    attachments: data.attachments ?? [],
    todos: data.todos ?? [],
    hidden: data.hidden === true,
    publicationDate: data.publicationDate ?? data.publicationMode ?? data.journalPublication ?? 'automatic',
    reminder: data.reminderMinutes ?? undefined,
    assignments: assignmentsOf(data).map(row => ({ ...row, attachments: row.attachments || [] }))
  }
}

/** Preserve timetable and journal fields owned by the school when writing the form. */
export function entryData(
  original: Partial<ItemData>,
  fields: ReturnType<typeof entryFields>,
  categoryDrafts: Record<string, string>,
  additionalContents: NonNullable<ItemData['additionalContents']>
): ItemData {
  const scheduled = isScheduled(fields.kind)
  const linkedTimetable = hasPronoteTimetable(original)
  const readOnlyJournal = journalIsReadOnly(original.journalAccess)
  const data: ItemData = {
    ...original,
    kind: fields.kind,
    title: linkedTimetable ? original.title ?? '' : fields.title.trim()
  }
  if (scheduled || fields.kind === 'task') {
    if (!linkedTimetable) {
      data.start = fields.start ? new Date(fields.start).toISOString() : undefined
      data.end = scheduled ? new Date(fields.end).toISOString() : undefined
    }
    data.reminderMinutes = data.start ? fields.reminder : undefined
  }
  if (scheduled) {
    if (!linkedTimetable) {
      data.group = fields.group.trim()
      data.location = fields.location.trim()
    }
    data.todos = fields.todos
  }
  if (fields.kind === 'lesson') {
    data.hidden = fields.hidden
    data.courseId = fields.courseId || undefined
  }
  else {
    data.content = fields.content.trim()
  }
  if (fields.kind === 'lesson' && !readOnlyJournal) {
    data.contentId = fields.primaryId
    data.plannedCategory = fields.primaryCategory
    data.content = fields.content
    data.contentOps = fields.contentOps
    data.categoryDrafts = categoryDrafts
    data.lessonTitle = fields.lessonTitle.trim()
    data.attachments = fields.attachments
    if (original.additionalContents || additionalContents.length) {
      data.additionalContents = additionalContents
    }
    data.assignments = fields.assignments
      .map(row => ({ ...row, text: row.text.trim() }))
      .filter(row => row.text || row.attachments.length)
    data.homework = homeworkText(data.assignments)
    // An untouched control must not turn a date read from PRONOTE into a permanent local override.
    const choice = fields.publicationDate
    if (choice && choice !== (original.publicationDate ?? original.publicationMode ?? original.journalPublication ?? 'automatic')) {
      const mode = choice === 'immediate' || choice === 'automatic' ? choice : undefined
      data.publicationMode = mode
      data.publicationDate = mode ? undefined : choice
    }
  }
  return data
}

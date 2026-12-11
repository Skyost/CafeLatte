import { assignmentsOf } from '../../shared/assignments.ts'
import { assignmentDate } from '../../shared/journal-blocks.ts'
import type { LessonAttachment } from '../../shared/lesson-document.ts'
import { visibilitySchool } from '../../shared/lesson-visibility.ts'
import type { PlannerItem } from '../../shared/planner.ts'
import { calendarJournal } from '../../shared/pronote-calendar.ts'
import { dateKey } from './planner.ts'

interface ExpectedAssignment {
  text: string
  attachments: LessonAttachment[]
  /** Provider documents belong to the journal where the homework was assigned. */
  itemId?: string
}

/** Resolve a yearless PRONOTE deadline against the date the homework was assigned. */
function deadlineDay(due: string | undefined, given: string) {
  const short = /^(\d{1,2})\/(\d{1,2})$/.exec(due || '')
  if (!short) {
    return assignmentDate(due)
  }
  const monthDay = short[2]!.padStart(2, '0') + '-' + short[1]!.padStart(2, '0')
  const year = Number(given.slice(0, 4)) + Number(monthDay < given.slice(5))
  return assignmentDate(year + '-' + monthDay)
}

/** Combine the work explicitly due in this PRONOTE lesson with dated assignments in the notebook. */
export function homeworkForLesson(lesson: PlannerItem, items: PlannerItem[]): ExpectedAssignment[] {
  const data = lesson.data
  const received = calendarJournal(String(data.sourceDescription || ''))?.received ?? []
  const result: ExpectedAssignment[] = received.map(({ text, attachments }) => ({ text, attachments }))
  if (!data.start || !data.group?.trim()) {
    return result
  }
  const group = data.group.trim().toLocaleLowerCase('fr')
  const school = visibilitySchool(data)
  const start = Date.parse(data.start), day = dateKey(data.start)
  const normalize = (text: string) => text.trim().replace(/\s+/gu, ' ').toLocaleLowerCase('fr')

  for (const { id, deleted, data: source } of items) {
    if (id === lesson.id || deleted || source.kind !== 'lesson' || source.sourceStatus === 'cancelled'
      || !source.start || Date.parse(source.start) >= start || !source.assignments?.length
      || source.group?.trim().toLocaleLowerCase('fr') !== group || visibilitySchool(source) !== school) {
      continue
    }
    if (source.teacherSubject && data.teacherSubject && source.teacherSubject !== data.teacherSubject) {
      continue
    }
    if (source.sourceId && data.sourceId && !source.teacherSubject && !data.teacherSubject
      && normalize(source.title) !== normalize(data.title)) {
      continue
    }
    const given = dateKey(source.start)
    for (const row of assignmentsOf(source)) {
      if (deadlineDay(row.due, given) !== day) {
        continue
      }
      const match = received.findIndex((entry, i) => !result[i]?.itemId && normalize(entry.text) === normalize(row.text)
        && deadlineDay(entry.given, given) === given)
      if (match >= 0) {
        result[match]!.itemId = id
        if (row.attachments?.length) {
          result[match]!.attachments = row.attachments
        }
      }
      else {
        result.push({ text: row.text, attachments: row.attachments || [], itemId: id })
      }
    }
  }
  return result
}

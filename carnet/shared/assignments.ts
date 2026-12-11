import { validAttachments, type LessonAttachment } from './lesson-document.ts'

/** Homework assigned in a lesson, with its provider identity when available. */
export interface Assignment {
  /** Native homework identifier retained on later edits. */
  id?: string
  /** Instructions shown to the class. */
  text: string
  /** Due date as supplied by the notebook or provider. */
  due?: string
  /** Materials needed to complete this assignment. */
  attachments?: LessonAttachment[]
}

/** Project structured assignments into the plain-text field used by older clients. */
export function homeworkText(rows: Assignment[]) {
  return rows.map(row => row.text).join('\n\n')
}

/** Older clients edit the plain-text field. Preserve a multiline legacy entry as one task. */
export function assignmentsOf(data: {
  assignments?: Assignment[]
  homework?: string
}): Assignment[] {
  if (
    Array.isArray(data.assignments)
    && (!('homework' in data) || homeworkText(data.assignments) === (data.homework || ''))
  ) {
    return data.assignments
  }
  return data.homework ? [{ text: data.homework }] : []
}

/** Check size limits, attachment references and the shape of submitted homework. */
export function validAssignments(value: unknown): value is Assignment[] {
  return (
    Array.isArray(value)
    && value.length <= 250
    && value.every(
      row =>
        row
        && (row.id === undefined || (typeof row.id === 'string' && row.id.length <= 300))
        && typeof row.text === 'string'
        && row.text.length <= 32000 && (row.attachments === undefined || validAttachments(row.attachments))
        && (row.due === undefined || (typeof row.due === 'string' && row.due.length <= 300))
    )
  )
}

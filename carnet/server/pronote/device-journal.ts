import { decodeTeacherJournal, type JournalSlot, teacherCategoryRows } from '@cafe-latte/pawnote/journal'
import { documentText, readFragment } from '../../shared/lesson-document.ts'
import { validCategoryName } from '../../shared/lesson-categories.ts'
import type { ItemData } from '../../shared/planner.ts'
import { calendarJournal } from '../../shared/pronote-calendar.ts'

type Row = Record<string, unknown>

/** A previously observed journal must never be treated as a first entry when a read omits it. */
export function hasPriorJournal(data: ItemData) {
  if (data.nativeJournalRead || data.journalAccess === 'locked' || data.journalPublication
    || data.lessonCategories?.length || data.contentId || data.additionalContents?.some(block => block.id)
    || data.assignments?.some(work => work.id)) {
    return true
  }
  const source = data.sourceSnapshot as ItemData | undefined
  const imported = calendarJournal(String(source?.sourceDescription || ''))
  return Boolean(imported?.blocks || imported?.assignments.length)
}

/** Convert native homework descriptions to the same plain text as the notebook editor. */
export function deviceJournalPage(data: unknown, course: string, includeLocked = false, slot?: JournalSlot) {
  const page = decodeTeacherJournal(data, course, includeLocked, slot)
  if (!page) {
    return
  }
  const assignments = page.assignments?.map(({ html, due }) => ({ text: documentText(readFragment(html).ops), due }))
  return { ...page, assignments }
}

export type DeviceJournalPage = NonNullable<ReturnType<typeof deviceJournalPage>>

/** Extract the available category rows from a teacher session response. */
export function schoolCategories(response: unknown) {
  const options = new Map<string, Row>()
  const categories = teacherCategoryRows(response)
  if (!categories || categories.length > 250) {
    return options
  }
  for (const category of categories) {
    if (!validCategoryName(category.L) || !category.N || typeof category.N !== 'string' || options.has(category.L)) {
      return new Map<string, Row>()
    }
    options.set(category.L, { N: category.N, ...(category.G != null && { G: category.G }) })
  }
  return options
}

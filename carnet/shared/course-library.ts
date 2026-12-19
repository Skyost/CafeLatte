import { assignmentsOf } from './assignments.ts'
import { blocksOf, hasLessonContent } from './journal-blocks.ts'
import { lessonCategoryKey } from './lesson-categories.ts'
import { documentFor, type LessonAttachment } from './lesson-document.ts'
import { visibilitySchool } from './lesson-visibility.ts'
import type { ItemData, PlannerItem } from './planner.ts'
import { sourceUuid } from './source-uuid.ts'

/** Whether a lesson holds something to keep in the library: content, a document or homework. */
export function hasReusableContent(data: ItemData) {
  return data.kind === 'lesson' && (hasLessonContent(data) || assignmentsOf(data).length > 0)
}

/** These are the only records accepted by a library import. */
export const libraryKinds = ['course', 'courseLevel', 'courseChapter', 'courseClass']
/** The same class label can refer to different schools. */
export function classKey(data: ItemData) {
  return JSON.stringify([visibilitySchool(data), (data.kind === 'courseClass' ? data.title : data.group || '').trim()])
}
/**
 * Stable ID of a class-to-level assignment, derived from school and class. Reassigning that class
 * updates the same record.
 */
export function classAssignmentId(data: ItemData) {
  return sourceUuid('course-class:' + classKey(data))
}
/** A retry after saving the course but before linking the lesson finds the original copy. */
export function importedCourseId(lessonId: string) {
  return sourceUuid('course-from:' + lessonId)
}

/**
 * Type a saved lesson's block carries as shown in its editor: a pending draft first, then the type
 * planned for a new block, then the one observed in PRONOTE.
 */
export function selectedCategory(data: Partial<ItemData>, index: number, id?: string, planned?: string) {
  const key = id ? lessonCategoryKey(id) : data.lessonCategories?.[index]?.key
  return (key && data.categoryDrafts?.[key]) || planned || (index === 0 && data.categoryDrafts?.single) || data.lessonCategories?.[index]?.name || undefined
}

/**
 * Build a reusable library session from teaching material in an agenda entry.
 * Copies blocks, types and homework instructions. Occurrence dates, homework
 * deadlines and PRONOTE block IDs are left out so another class can reuse it.
 *
 * @param materialize - Resolve each PRONOTE resource to a portable attachment.
 * A failed resolution rejects the collection before the caller can save the course.
 */
export async function collectCourse(data: ItemData, levelId: string | undefined, materialize: (file: LessonAttachment) => Promise<LessonAttachment>) {
  async function files(rows: LessonAttachment[] = []) {
    const result: LessonAttachment[] = []
    for (const row of rows) {
      if (row.providerName) {
        result.push(await materialize(row))
      }
      else if (row.fileId) {
        result.push({ label: row.label, fileId: row.fileId })
      }
      else {
        result.push({ label: row.label, url: row.url })
      }
    }
    return result
  }
  const category = (index: number, id?: string, planned?: string) => selectedCategory(data, index, id, planned)
  const course: ItemData = {
    kind: 'course', title: (data.lessonTitle?.trim() || data.title).slice(0, 300),
    levelId, content: data.content || '', contentOps: documentFor(data),
    lessonTitle: data.lessonTitle, plannedCategory: category(0, data.contentId, data.plannedCategory),
    attachments: await files(data.attachments), additionalContents: [], assignments: []
  }
  for (const [i, block] of (data.additionalContents || []).entries()) {
    course.additionalContents!.push({ title: block.title, ops: block.ops, plannedCategory: category(i + 1, block.id, block.plannedCategory), attachments: await files(block.attachments) })
  }
  for (const row of assignmentsOf(data)) {
    course.assignments!.push({ text: row.text, attachments: await files(row.attachments) })
  }
  return course
}

/** Level archives include the classification needed to restore them on another device. */
export function levelRows(items: PlannerItem[], levelId?: string) {
  return items.filter(row => !row.deleted && libraryKinds.includes(row.data.kind) && (!levelId || row.id === levelId || row.data.levelId === levelId))
}

/** Index scheduled uses of each course once. Each class keeps its own occurrence and date. */
export function courseSessions(items: PlannerItem[]) {
  const result = new Map<string, PlannerItem[]>()
  for (const row of items) {
    const { courseId, start, kind } = row.data
    if (row.deleted || kind !== 'lesson' || !courseId || !start) {
      continue
    }
    const group = result.get(courseId)
    if (group) {
      group.push(row)
    }
    else {
      result.set(courseId, [row])
    }
  }
  for (const group of result.values()) {
    group.sort((a, b) => Date.parse(a.data.start!) - Date.parse(b.data.start!))
  }
  return result
}

/** The library is an alphabetical collection of teaching material, independent of the timetable. */
export function orderedCourses(items: PlannerItem[]) {
  return items.filter(i => !i.deleted && i.data.kind === 'course').sort((a, b) => a.data.title.localeCompare(b.data.title, 'fr'))
}

/** Reading order of the shelf: by level, or by chapter inside one level, with unclassified plans last. */
export function courseGroups(items: PlannerItem[], levelId?: string) {
  const names = new Map(items.filter(i => !i.deleted).map(i => [i.id, i.data.title]))
  const chapter = (row: PlannerItem) => names.get(row.data.chapterId || '') || ''
  const heading = (row: PlannerItem) => levelId ? chapter(row) : names.get(row.data.levelId || '') || ''
  const compare = (a: string, b: string) => Number(!a) - Number(!b) || a.localeCompare(b, 'fr')
  const courses = orderedCourses(items).filter(i => !levelId || i.data.levelId === levelId)
    .sort((a, b) => compare(heading(a), heading(b)) || compare(chapter(a), chapter(b)))
  return [...Map.groupBy(courses, heading)].map(([title, rows]) => ({ title, courses: rows }))
}

/** Only merge unambiguous, substantive matches. A timetable title alone never identifies a course. */
export function matchingCourse(items: PlannerItem[], incoming: ItemData) {
  function contents(data: ItemData) {
    return JSON.stringify([blocksOf(data).map(b => [b.title, b.plannedCategory, b.ops, b.attachments]),
      assignmentsOf(data).map(a => [a.text, a.due, a.attachments || []])])
  }
  if (!(incoming.content?.trim() || incoming.lessonTitle?.trim() || incoming.attachments?.length || incoming.additionalContents?.length || incoming.assignments?.length)) {
    return
  }
  const key = contents(incoming)
  const matches = items.filter(row => !row.deleted && row.data.kind === 'course' && row.data.title === incoming.title
    && row.data.levelId === incoming.levelId && contents(row.data) === key)
  return matches.length === 1 ? matches[0] : undefined
}

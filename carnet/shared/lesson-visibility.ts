import type { ItemData, PlannerItem } from './planner.ts'

/** Linked lessons use their canonical teacher portal. Detached and local lessons retain their own scope. */
export function visibilitySchool(data: ItemData) {
  return data.schoolPortal || data.schoolId || data.visibilitySchool || ''
}

/** The same title at two different schools represents two independent rules. Shared with the mobile client. */
export function lessonTypeKey(data: ItemData) {
  return JSON.stringify([visibilitySchool(data), data.title.trim().toLowerCase().replace(/\s+/gu, ' ')])
}

/** All three ways to hide a lesson share the agenda's “show hidden” control. */
export function hiddenInAgenda(item: { data: Pick<ItemData, 'hidden' | 'hiddenByAbsence'>, hiddenByRule?: boolean }) {
  return Boolean(item.data.hidden || item.data.hiddenByAbsence || item.hiddenByRule)
}

/** Apply active rules on read, without changing any occurrence or its individual visibility flag. */
export function visibleNotebookItems(records: PlannerItem[]) {
  const active = records.filter(row => !row.deleted && row.data.sourceCalendarKind !== 'excluded')
  const rules = new Set(active.filter(row => row.data.kind === 'lessonVisibility').map(row => lessonTypeKey(row.data)))
  if (!rules.size) {
    return active
  }
  return active.filter(row => row.data.kind !== 'lessonVisibility').map(row =>
    row.data.kind === 'lesson' && rules.has(lessonTypeKey(row.data)) ? { ...row, hiddenByRule: true } : row)
}

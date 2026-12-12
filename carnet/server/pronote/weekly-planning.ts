import type { TimetableClassLesson } from '@cafe-latte/pawnote'

type TimetableLesson = Pick<TimetableClassLesson, 'id' | 'groupNames' | 'subject'>

/** Match the subject and class of a calendar export against PRONOTE's timetable labels. */
export function sameTeachingClass(course: TimetableLesson, title: string, group: string) {
  const normalize = (s: string) => s.normalize('NFKD').replace(/\p{M}/gu, '').toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, ' ').trim()
  const subject = normalize(course.subject?.name || ''), expectedGroup = normalize(group)
  return !!subject && !!expectedGroup && (' ' + normalize(title) + ' ').includes(' ' + subject + ' ')
    && normalize(course.groupNames.join(', ')) === expectedGroup
}

/** Narrow simultaneous lessons by provider identity first, then by class and subject when available. */
export function timetableCandidates<T extends TimetableLesson>(atTime: T[], start: string, sourceId?: string, group = '', title = '') {
  const exact = atTime.filter(c => JSON.stringify([c.id, start]) === sourceId)
  if (exact.length) {
    return exact
  }
  if (atTime.length <= 1) {
    return atTime
  }
  const same = title && group ? atTime.filter(c => sameTeachingClass(c, title, group)) : []
  return same.length ? same : atTime.filter(c => c.groupNames.join(', ') === group)
}

/** Last provider version stored for one journal section. */
export interface ObservedSection {
  /** Stored journal section name, used to match the corresponding remote section. */
  field: string
  /** Serialized last native observation, or null when no comparison baseline is available. */
  native_observed: string | null
}

/**
 * A week shared by another lesson's read may predate this lesson's last detailed read, possibly on another server.
 * Use it only when it repeats what was last observed, so the comparison cannot restore older content or types.
 * A missing journal has no `remote` sections and must match empty observations.
 */
export function repeatsLastRead(observed: ObservedSection[], remote: Record<string, unknown> | undefined, knownCategories: unknown, categories: unknown) {
  if (observed.some(({ field, native_observed }) => native_observed != null
    && JSON.stringify(remote?.[field] ?? []) !== native_observed)) {
    return false
  }
  return !remote || knownCategories === undefined || JSON.stringify(knownCategories) === JSON.stringify(categories)
}

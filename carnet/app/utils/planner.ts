import type { ItemData, PlannerItem } from '~/composables/useWorkspace'
import { assignmentDate, assignmentDue } from '../../shared/journal-blocks.ts'

export { kindNames, sectionNames, sectionPaths, type Section } from '@cafe-latte/web/notebook'

/** Check whether an item belongs on the agenda. */
const isScheduled = (data: ItemData) =>
  Boolean(data.start && ['lesson', 'meeting', 'council', 'task'].includes(data.kind))
/** Show the school's hostname when the supplied portal is a URL. */
export function schoolName(portal: string) {
  try {
    return new URL(portal).host || portal
  }
  catch {
    return portal
  }
}
/** Format a notebook date with the French locale. */
export const formatDate = (value: Date | string, options: Intl.DateTimeFormatOptions) =>
  new Intl.DateTimeFormat('fr-FR', options).format(new Date(value))
/** Show local hours and minutes in the daily schedule. */
export const hour = (value: string | Date) => formatDate(value, { hour: '2-digit', minute: '2-digit' })
/** Build a local calendar date key without converting it to UTC. */
export function dateKey(date: Date | string) {
  const value = new Date(date)
  return [
    value.getFullYear(),
    String(value.getMonth() + 1).padStart(2, '0'),
    String(value.getDate()).padStart(2, '0')
  ].join('-')
}
/** Format a timestamp for a local date-time form input. */
export function localInput(value: Date | string) {
  const date = new Date(value)
  return (
    dateKey(date)
    + 'T'
    + [date.getHours(), date.getMinutes()].map(n => String(n).padStart(2, '0')).join(':')
  )
}
/** Move by local calendar days, preserving wall time across clock changes. */
export function plusDays(date: Date, count: number) {
  const next = new Date(date)
  next.setDate(next.getDate() + count)
  return next
}
/** Return the seven local dates of the week containing the selected date, starting on Monday. */
export function weekDays(date: Date) {
  const monday = plusDays(date, -((date.getDay() + 6) % 7))
  return Array.from({ length: 7 }, (_, i) => plusDays(monday, i))
}
/** Keep a weekend column if any scheduled entry overlaps that weekday in its September–August school year. */
export function occupiedWeekendDay(day: Date, items: PlannerItem[]) {
  const year = day.getFullYear() - (day.getMonth() < 8 ? 1 : 0)
  const from = +new Date(year, 8, 1), until = +new Date(year + 1, 8, 1)
  return items.some(({ deleted, data }) => {
    if (deleted || !isScheduled(data)) {
      return false
    }
    const start = Date.parse(data.start!)
    // A deadline occupies its own day. An interval ending exactly at midnight excludes the next day.
    const end = Math.max(start + 1, data.end ? Date.parse(data.end) : start)
    const first = Math.max(from, start), last = Math.min(until, end)
    if (first >= last) {
      return false
    }
    const date = new Date(first)
    const offset = (day.getDay() - date.getDay() + 7) % 7
    return +new Date(date.getFullYear(), date.getMonth(), date.getDate() + offset) < last
  })
}
/** Keep the replacement ahead of a cancellation, even when a refresh reorders the rows. */
export function compareSchedule(a: PlannerItem, b: PlannerItem, newestFirst = false) {
  const chronology = Date.parse(a.data.start!) - Date.parse(b.data.start!)
  return (newestFirst ? -chronology : chronology)
    || Number(a.data.sourceStatus === 'cancelled') - Number(b.data.sourceStatus === 'cancelled')
    || a.id.localeCompare(b.id)
}

/** Return active events overlapping the selected day in start-time order. */
export function eventsForDate(items: PlannerItem[], day: Date) {
  const start = new Date(day).setHours(0, 0, 0, 0)
  const end = plusDays(new Date(start), 1).getTime()
  return items
    .filter(({ deleted, data }) => {
      if (deleted || !isScheduled(data)) {
        return false
      }
      const from = Date.parse(data.start!)
      const until = data.end ? Date.parse(data.end) : from
      return from < end && (until > start || from >= start)
    })
    .sort(compareSchedule)
}
/** Extract a displayable error message for an unsuccessful notebook operation. */
export function errorText(err: unknown) {
  return err instanceof Error ? err.message : 'L’opération a échoué. Réessayez.'
}
/**
 * Describe when PRONOTE shows a journal to students, such as « Visible depuis le jeudi 3 décembre ».
 * Accepts YYYY-MM-DD or DD/MM/YYYY.
 */
export function journalVisibility(value: string | undefined, today = new Date()) {
  const iso = assignmentDate(value)
  if (!iso) {
    return undefined
  }
  return (iso <= dateKey(today) ? 'Visible depuis le ' : 'Visible à partir du ') + assignmentDue(iso)
}

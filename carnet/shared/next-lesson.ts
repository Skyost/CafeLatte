import { hiddenInAgenda } from './lesson-visibility.ts'
import type { PlannerItem } from './planner.ts'

type ScheduledItem = Pick<Partial<PlannerItem>, 'deleted' | 'hiddenByRule'> & {
  data: { kind: string, start?: string, end?: string, hidden?: boolean, hiddenByAbsence?: boolean, sourceStatus?: string }
}

/**
 * Select the ongoing visible lesson first, then the earliest upcoming lesson
 * intersecting the displayed local days. Deleted, hidden and cancelled lessons
 * are ignored. A lesson without an end is treated as lasting one hour.
 *
 * @param firstDay - First displayed civil day (defaults to today).
 * @param lastDay - Last displayed civil day, inclusive.
 * @returns The original item and whether it is in progress, or undefined if none qualify.
 */
export function nextLesson<T extends ScheduledItem>(items: T[], now: Date, firstDay = now, lastDay = firstDay) {
  const first = new Date(firstDay).setHours(0, 0, 0, 0)
  const until = new Date(lastDay.getFullYear(), lastDay.getMonth(), lastDay.getDate() + 1).getTime()
  const earliest = Math.max(now.getTime(), first)
  if (earliest >= until) {
    return
  }

  let best: { item: T, current: boolean, start: number } | undefined
  for (const item of items) {
    const { kind, start, end, sourceStatus } = item.data
    if (kind !== 'lesson' || item.deleted || hiddenInAgenda(item) || sourceStatus === 'cancelled' || !start) {
      continue
    }
    const from = Date.parse(start), to = end ? Date.parse(end) : from + 3_600_000
    if (!(from < until && to > earliest)) {
      continue
    }
    const current = from <= now.getTime() && now.getTime() < to
    if (!best || (current && !best.current) || (current === best.current && from < best.start)) {
      best = { item, current, start: from }
    }
  }
  return best && { item: best.item, current: best.current }
}

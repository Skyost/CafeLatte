import { type ItemData, type PlannerItem, validateItem } from '../../shared/planner.ts'
import { sourceUuid } from '../../shared/source-uuid.ts'

/** Prepare and validate the entire series before the first write. Only the first item carries content. */
export async function planSeries(id: string, data: ItemData, repeats: ItemData[]) {
  const following = await Promise.all(repeats.map(async entry => ({
    id: await sourceUuid('repeat:' + id + ':' + entry.start),
    data: { ...entry, group: data.group, location: data.location, reminderMinutes: data.reminderMinutes }
  })))
  const entries = [{ id, data }, ...following]
  for (const entry of entries) {
    const issue = validateItem(entry.data)
    if (issue) {
      throw Error(issue)
    }
  }
  return entries
}

/** Resume acknowledged creations only. The server checks missing responses against revision zero. */
export async function resumeSeries(
  entries: Awaited<ReturnType<typeof planSeries>>,
  known: PlannerItem[],
  create: (data: ItemData, id: string, base: number) => Promise<PlannerItem>,
  check: () => void
) {
  const byId = new Map(known.map(row => [row.id, row]))
  let first: PlannerItem | undefined
  for (const entry of entries) {
    check()
    const current = byId.get(entry.id)
    const saved = current?.revision === 1 && !current.deleted && JSON.stringify(current.data) === JSON.stringify(entry.data)
      ? current
      : await create(entry.data, entry.id, 0)
    first ??= saved
  }
  check()
  return first!
}

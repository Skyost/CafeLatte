import type { PlannerItem } from '#shared/planner'
import { api } from './api'
import { mode, records, ticket, timetableLoaded } from './state'

/** Read the changes of the account since the last applied page, until the notebook is complete. */
export async function loadRemote() {
  const reload = ++ticket.refresh
  const account = ticket.generation
  let more: boolean
  do {
    const page = await api<{ items: PlannerItem[], cursor?: number, reset?: boolean, more?: boolean }>('items?after=' + ticket.cursor)
    if (account !== ticket.generation || reload !== ticket.refresh) {
      return
    }
    const rows = new Map((page.reset ? [] : records.value).map(i => [i.id, i]))
    for (const item of page.items) {
      if ((rows.get(item.id)?.revision ?? 0) <= item.revision) {
        rows.set(item.id, item)
      }
    }
    records.value = [...rows.values()]
    ticket.cursor = page.cursor ?? 0
    more = page.more === true
  } while (more)
  timetableLoaded.value = true
}

/** Keep a newer copy of an entry returned by the server, such as a lesson just read from PRONOTE. */
export function adoptItem(item: PlannerItem) {
  if (mode.value !== 'account') {
    return
  }
  // Delta pages already merge by revision. Keep their cursor and the order of simultaneous lessons.
  const index = records.value.findIndex(row => row.id === item.id)
  if (index < 0) {
    records.value.push(item)
  }
  else if (records.value[index]!.revision < item.revision) {
    records.value[index] = item
  }
}

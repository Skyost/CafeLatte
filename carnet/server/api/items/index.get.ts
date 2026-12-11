import { database } from '#platform'

/**
 * Without `after`, return all of this notebook’s records including tombstones.
 * With a nonnegative change cursor, return a page with the next cursor, reset
 * indicator, pagination flag and account ID for incremental synchronization.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event), db = await database(event)
  const after = getQuery(event).after
  if (after === undefined) {
    return { items: await listItems(db, email) }
  }
  if (typeof after !== 'string' || !/^\d+$/.test(after) || !Number.isSafeInteger(Number(after))) {
    problem(400, 'Position de synchronisation invalide.')
  }
  return { ...await changedItems(db, email, Number(after)), accountId: event.context.notebookId }
})

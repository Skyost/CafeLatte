import { database } from '#platform'

/**
 * Recompute pending journal operations and conflict counts for the notebook. An optional item ID is
 * validated. Publishing to PRONOTE uses the teacher write action.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event),
    db = await database(event)
  await requireSubscription(event, email)
  const itemId = event.context.input?.itemId
  if (itemId !== undefined) {
    await journalItem(db, email, String(itemId))
  }
  return syncJournal(db, email)
})

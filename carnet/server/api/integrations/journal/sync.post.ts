import { database } from '#platform'

export default defineEventHandler(async (event) => {
  const email = await currentEmail(event),
    db = await database(event)
  await requireSubscription(event, email)
  const itemId = event.context.input?.itemId
  if (itemId !== undefined) await journalItem(db, email, String(itemId))
  return syncJournal(db, email)
})

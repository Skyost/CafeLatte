import { database } from '#platform'

export default defineEventHandler(async (event) => {
  const email = await currentEmail(event),
    db = await database(event),
    input = event.context.input
  await requireSubscription(event, email)
  if (
    !input
    || typeof input.itemId !== 'string'
    || !Number.isSafeInteger(input.revision)
    || !['local', 'remote'].includes(input.choice)
  )
    problem(400, 'Choix de résolution invalide.')
  await journalLock(db, email, () => resolveJournal(db, email, input))
  return { ok: true }
})

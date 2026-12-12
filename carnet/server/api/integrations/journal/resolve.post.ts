import { database } from '#platform'

/**
 * Apply the teacher’s local or remote choice under the account journal lock. The supplied item
 * revision protects a newer edit from a stale resolution.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event),
    db = await database(event),
    input = event.context.input
  await requireSubscription(event, email)
  if (
    !input
    || typeof input.itemId !== 'string'
    || !Number.isSafeInteger(input.revision)
    || !['local', 'remote', 'restore'].includes(input.choice)
  ) {
    problem(400, 'Choix de résolution invalide.')
  }
  await journalLock(event, db, email, () => resolveJournal(db, email, input), 'interactive')
  return { ok: true }
})

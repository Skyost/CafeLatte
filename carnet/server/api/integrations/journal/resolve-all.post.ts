import { database } from '#platform'

/** Apply one choice to the exact set of conflicts shown before confirmation. */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  await requireSubscription(event, email)
  const input = event.context.input
  if (typeof input?.version !== 'string' || !/^[a-f0-9]{64}$/.test(input.version)
    || !['local', 'remote'].includes(input.choice)) {
    problem(400, 'Choix de résolution invalide.')
  }
  const db = await database(event)
  return journalLock(event, db, email, () => resolveAllJournals(db, email, input.version, input.choice), 'interactive')
})

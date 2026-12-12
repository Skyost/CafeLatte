import { database } from '#platform'

/**
 * Disconnect the standalone calendar feed. Linked teacher accounts must be unpaired through the
 * teacher endpoint first.
 */
export default defineEventHandler(async (event) => {
  const db = await database(event),
    email = await currentEmail(event)
  return journalLock(event, db, email, async () => {
    if ((await db.rows('SELECT email FROM teacher_links WHERE email=?', email)).length) {
      problem(409, 'Dissociez d’abord le compte professeur dans la rubrique Pronote.')
    }
    await db.run('DELETE FROM feeds WHERE email=?', email)
    return { ok: true }
  })
})

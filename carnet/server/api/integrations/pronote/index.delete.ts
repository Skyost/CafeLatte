import { database } from '#platform'

export default defineEventHandler(async (event) => {
  const db = await database(event),
    email = await currentEmail(event)
  return journalLock(db, email, async () => {
    if ((await db.rows('SELECT email FROM teacher_links WHERE email=?', email)).length)
      problem(409, 'Dissociez d’abord le compte professeur dans la rubrique Pronote.')
    await db.run('DELETE FROM feeds WHERE email=?', email)
    return { ok: true }
  })
})

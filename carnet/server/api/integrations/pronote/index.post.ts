import { database } from '#platform'

/**
 * Import a standalone calendar feed before saving its sealed URL. A linked teacher account owns its
 * feed and must be managed through the teacher connection.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  await requireSubscription(event, email)
  await limit(event, 'connect-feed:' + email, 12, 600_000)
  const db = await database(event)
  return journalLock(event, db, email, async () => {
    if ((await db.rows('SELECT email FROM teacher_links WHERE email=?', email)).length) {
      problem(409, 'Ce calendrier appartient au compte professeur lié. Gérez sa liaison dans la rubrique Pronote.')
    }
    const sealed = await sealFeed(event, email, event.context.input.url)
    const changed = await syncFeed(event, email, sealed)
    await db.run(
      'INSERT INTO feeds(email,url,last_refresh) VALUES(?,?,?) ON CONFLICT(email) DO UPDATE SET url=excluded.url,last_refresh=excluded.last_refresh',
      email,
      sealed,
      Date.now()
    )
    return { changed }
  })
})

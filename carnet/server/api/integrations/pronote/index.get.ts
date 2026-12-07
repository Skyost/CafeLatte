import { database } from '#platform'

/**
 * Report whether calendar sources are connected and the oldest refresh time across them. A zero
 * timestamp means no recorded refresh.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event),
    db = await database(event)
  const feeds = await db.rows<{ last_refresh: number, school: number }>(
    'SELECT last_refresh,0 AS school FROM feeds WHERE email=? UNION ALL SELECT last_refresh,1 AS school FROM teacher_links WHERE email=? AND (url IS NOT NULL OR device IS NOT NULL)',
    email,
    email
  )
  return {
    connected: feeds.length > 0,
    linkedSchool: feeds.some(f => f.school === 1),
    lastRefresh: feeds.length ? Math.min(...feeds.map(f => f.last_refresh)) : 0
  }
})

import { database } from '#platform'
import { type H3Event, isError } from 'h3'
import type { Database } from './platform-types'

interface CalendarSource {
  url: string | null
  device: string | null
  native_id: string | null
  last_refresh: number
  portal: string | null
  identity: string | null
}
const sources = `SELECT email,url,last_refresh,portal,identity,device,native_id FROM teacher_links WHERE url IS NOT NULL OR device IS NOT NULL
  UNION ALL SELECT email,url,last_refresh,NULL,NULL,NULL,NULL FROM feeds`

/** List the account's calendar sources eligible for a refresh. */
export function calendarsFor(db: Database, email: string) {
  return db.rows<CalendarSource>('SELECT * FROM (' + sources + ') WHERE email=?', email)
}

/** Refresh a calendar using the linked school or its saved feed. */
export async function refreshCalendar(event: H3Event, db: Database, email: string, feed: CalendarSource) {
  const school = feed.portal && feed.identity ? { portal: feed.portal, identity: feed.identity } : undefined
  const changed = feed.url
    ? await syncFeed(event, email, feed.url, school)
    : await refreshTeacherDevice(event, db, email, { ...feed, ...school! })
  if (feed.portal) {
    await db.run('UPDATE teacher_links SET last_refresh=? WHERE email=? AND portal=? AND url IS ?', Date.now(), email, feed.portal, feed.url)
  }
  else {
    await db.run('UPDATE feeds SET last_refresh=? WHERE email=? AND url=?', Date.now(), email, feed.url)
  }
  return changed
}

/** Process the oldest due calendar. An unsuccessful source yields to the others until its next interval. */
export async function refreshNextCalendar(event: H3Event, db: Database, interval: number) {
  const cutoff = Date.now() - interval
  const { allowedEmails } = instanceConfig(event).access
  const [candidate] = await db.rows<{ email: string, scope: string, id: string }>(`
    SELECT s.email,coalesce(s.portal,'') scope,n.id FROM (${sources}) s JOIN notebook_accounts n ON n.email=s.email LEFT JOIN calendar_attempts a
    ON a.email=s.email AND a.scope=coalesce(s.portal,'')
    WHERE max(s.last_refresh,coalesce(a.attempted,0))<=?
    AND (? OR s.email IN (SELECT value FROM json_each(?)))
    ORDER BY max(s.last_refresh,coalesce(a.attempted,0)),s.email,scope LIMIT 1`,
  cutoff, Number(!allowedEmails.length), JSON.stringify(allowedEmails))
  if (!candidate) {
    return { processed: 0, idle: true }
  }
  const { email, scope } = candidate
  // Each parallel job keeps the identity it selected before contacting the school.
  event = Object.create(event, { context: { value: { ...event.context, notebookId: candidate.id } } }) as H3Event
  db = await database(event)
  const claimed = await db.rows(`INSERT INTO calendar_attempts(email,scope,attempted) VALUES(?,?,?)
    ON CONFLICT(email,scope) DO UPDATE SET attempted=excluded.attempted WHERE attempted<=? RETURNING attempted`,
  email, scope, Date.now(), cutoff)
  if (!claimed.length) {
    return { processed: 0 }
  }
  return journalLock(event, db, email, async () => {
    const source = (await calendarsFor(db, email)).find(s => (s.portal || '') === scope)
    if (!source || source.last_refresh > cutoff || !(await subscription(event, email)).active) {
      return { processed: 0 }
    }
    return { processed: 1, changed: await refreshCalendar(event, db, email, source) }
  })
}

/**
 * Refresh due calendars until none remain, the batch is full or the time budget runs out. A few run at once.
 * A failing calendar waits for its next interval. A rate limit stops the batch, since PRONOTE throttles the server.
 */
export async function refreshDueCalendars(event: H3Event, db: Database, interval: number, { limit = 24, budgetMs = 45_000, parallel = 3 } = {}) {
  const deadline = Date.now() + budgetMs
  let processed = 0, failed = 0, started = 0, stop = false
  async function worker() {
    while (!stop && started < limit && Date.now() < deadline) {
      started++
      try {
        const result = await refreshNextCalendar(event, db, interval)
        if ('idle' in result) {
          stop = true
        }
        processed += result.processed
      }
      catch (error) {
        failed++
        if (isError(error) && error.statusCode === 429) {
          stop = true
        }
        else if (import.meta.dev) {
          console.warn('[calendrier] Actualisation impossible :', error)
        }
      }
    }
  }
  await Promise.all(Array.from({ length: parallel }, worker))
  return { processed, failed }
}

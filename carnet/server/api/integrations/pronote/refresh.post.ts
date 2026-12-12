import { database } from '#platform'

/**
 * Refresh calendars for the requested portal, or all connected sources when
 * omitted. A forced refresh bypasses the freshness check. In a multi-source
 * refresh, successful imports remain committed if another source fails.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event),
    db = await database(event)
  await requireSubscription(event, email)
  const force = event.context.input?.force === true
  return journalLock(event, db, email, async () => {
    const portal = event.context.input?.portal
    const feeds = await calendarsFor(db, email)
    const selected = feeds.filter(f => !portal || f.portal === portal)
    if (!selected.length) {
      problem(404, 'Aucun calendrier pour cet établissement.')
    }
    const due = selected.filter(
      f => force || Date.now() - f.last_refresh >= 60000
    )
    if (due.length) {
      await limit(event, 'refresh-feed:' + email, 10, 600000)
    }
    let changed = 0
    const failures: string[] = []
    for (const feed of due) {
      try {
        changed += await refreshCalendar(event, db, email, feed)
      }
      catch (error) {
        if (due.length === 1) {
          throw error
        }
        failures.push(feed.portal ? new URL(feed.portal).hostname : 'iCal')
      }
    }
    if (failures.length) {
      problem(
        502,
        'Actualisation incomplète pour ' + failures.join(', ') + '. Les autres calendriers ont été traités.'
      )
    }
    return { changed }
  }, force ? 'interactive' : 'none')
})

import { Temporal } from '@js-temporal/polyfill'
import type { InstanceConfig } from '../config'
import type { Database } from './platform-types'

type Settings = Pick<InstanceConfig, 'annualReset'> & { calendar: Pick<InstanceConfig['calendar'], 'timezone'> }

/** Use the school's civil midnight even when the server runs in UTC. */
function schoolDate(now: number, config: Settings) {
  return Temporal.Instant.fromEpochMilliseconds(now).toZonedDateTimeISO(config.calendar.timezone).toPlainDate()
}

/** The cutoff is the start of August 30 in the instance's calendar timezone. */
function annualCutoff(date: Temporal.PlainDate) {
  return date.with({ month: 8, day: 30 })
}

/** Teachers can back up their notebook from June 1 until the cutoff. */
export function schoolYearSchedule(now: number, config: Settings) {
  const date = schoolDate(now, config)
  const cutoff = annualCutoff(date)
  const showNotice = config.annualReset && date.month >= 6 && Temporal.PlainDate.compare(date, cutoff) < 0
  return { enabled: config.annualReset, noticeDate: showNotice ? cutoff.toString() : null }
}

/**
 * Advance the stored school-year deadline in the instance calendar timezone.
 * First use arms the next deadline. A previously armed deadline can be caught
 * up after downtime. Only dated lessons, meetings, councils and tasks ending
 * before that cutoff are cleared (using the start when no end is supplied).
 *
 * Each batch replaces old payloads with revisioned tombstones for offline
 * clients. The saved deadline advances once no matching rows remain. Disabling
 * the feature disarms the schedule.
 * @param now - Unix time in milliseconds used to select the local school date.
 * @param budgetMs - Time budget checked after each committed batch.
 */
export async function resetSchoolYear(db: Database, now: number, config: Settings, budgetMs = 20_000) {
  if (!config.annualReset) {
    await db.run('DELETE FROM school_year_reset WHERE id=1')
    return
  }
  const date = schoolDate(now, config)
  const cutoffThisYear = annualCutoff(date)
  const next = Temporal.PlainDate.compare(date, cutoffThisYear) < 0 ? cutoffThisYear : cutoffThisYear.add({ years: 1 })
  await db.run('INSERT OR IGNORE INTO school_year_reset(id,due) VALUES(1,?)', next.toString())
  const [state] = await db.rows<{ due: string }>('SELECT due FROM school_year_reset WHERE id=1')
  if (!state || state.due > date.toString()) {
    return
  }
  const due = Temporal.PlainDate.from(state.due)
  const cutoff = due.toZonedDateTime(config.calendar.timezone).toInstant().toString()
  const expired = `json_extract(data,'$.kind') IN ('lesson','meeting','council','task')
    AND julianday(coalesce(json_extract(data,'$.end'),json_extract(data,'$.start'))) < julianday(?)`
  // Bound each transaction and the whole run. Concurrent or retried runs recheck the armed deadline inside the transaction.
  const started = Date.now()
  do {
    await db.batch([{
      sql: 'UPDATE school_year_reset SET last_cutoff=? WHERE due=?',
      args: [cutoff, state.due]
    }, {
      sql: `UPDATE items SET data='{"kind":"note","title":"Fiche effacée","annualReset":true}',deleted=1,revision=revision+1
        WHERE rowid IN (SELECT rowid FROM items WHERE ${expired} LIMIT 500)
        AND EXISTS(SELECT 1 FROM school_year_reset WHERE due=?)`,
      args: [cutoff, state.due]
    }, {
      sql: `UPDATE school_year_reset SET due=? WHERE due=? AND NOT EXISTS(SELECT 1 FROM items WHERE ${expired})`,
      args: [due.add({ years: 1 }).toString(), state.due, cutoff]
    }])
    const [remaining] = await db.rows('SELECT id FROM school_year_reset WHERE due=?', state.due)
    if (!remaining) {
      break
    }
  } while (Date.now() - started < budgetMs)
}

import { Buffer } from 'node:buffer'
import { timingSafeEqual } from 'node:crypto'
import { database } from '#platform'
import { exportCalendar, type CalendarKind } from '../../shared/calendar-export'
import { hiddenInAgenda, visibleNotebookItems } from '../../shared/lesson-visibility'
import type { PlannerItem } from '../../shared/planner'

/** A calendar reader has only its signed link. Never accept a session in its place. */
export default defineEventHandler(async (event) => {
  const key = getQuery(event).key
  const match = typeof key === 'string' && /^([a-f0-9]{32})\.([a-f0-9]{64})$/.exec(key)
  if (!match || !timingSafeEqual(Buffer.from(match[2]!), Buffer.from(await sign(event, 'calendar:' + match[1])))) {
    problem(404, 'Calendrier indisponible.')
  }
  const id = match[1]!
  const db = await database(event)
  const [account] = await db.rows<{ email: string, calendar_kinds: string, cursor: number }>(
    `SELECT email,calendar_kinds,(SELECT max(sequence) FROM item_changes WHERE email=a.email) AS cursor
     FROM notebook_accounts a WHERE calendar_id=?`, id)
  if (!account || !emailAllowed(event, account.email)) {
    problem(404, 'Calendrier indisponible.')
  }
  const origin = publicOrigin(event) || getRequestURL(event).origin
  const etag = 'W/"' + await digest([id, account.calendar_kinds, account.cursor, origin].join('|')) + '"'
  setHeader(event, 'ETag', etag)
  if (getHeader(event, 'if-none-match') === etag) {
    return sendNoContent(event, 304)
  }

  // Project only timetable fields and the keys needed for matching visibility rules.
  // Join again on the active link so a re-created account cannot supply the old feed.
  const kinds: CalendarKind[] = JSON.parse(account.calendar_kinds)
  const rows = await db.rows<{ id: string, revision: number, projection: string }>(
    `SELECT i.id,i.revision,json_object(
      'kind',data->>'kind','title',data->>'title','group',data->>'group','location',data->>'location',
      'start',data->>'start','end',data->>'end','reminderMinutes',data->>'reminderMinutes',
      'done',data->>'done','hidden',data->>'hidden','hiddenByAbsence',data->>'hiddenByAbsence',
      'sourceStatus',data->>'sourceStatus','sourceCalendarKind',data->>'sourceCalendarKind',
      'schoolId',data->>'schoolId','schoolPortal',data->>'schoolPortal','visibilitySchool',data->>'visibilitySchool'
    ) AS projection FROM items i JOIN notebook_accounts a ON i.email=a.email
    WHERE a.calendar_id=? AND a.calendar_kinds=? AND i.deleted=0
      AND data->>'kind' IN ('lessonVisibility',${kinds.map(() => '?').join(',')}) ORDER BY i.id`,
    id, account.calendar_kinds, ...kinds)
  const items: PlannerItem[] = rows.map(row => ({ id: row.id, revision: row.revision, deleted: false, data: JSON.parse(row.projection) }))
  setHeader(event, 'Content-Type', 'text/calendar; charset=utf-8')
  setHeader(event, 'Content-Disposition', 'inline; filename="cafe-latte.ics"')
  return exportCalendar(visibleNotebookItems(items).filter(item => !hiddenInAgenda(item)), origin)
})

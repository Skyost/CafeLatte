import { database } from '#platform'
import { calendarLimit, matchCalendar, mergeLesson, readCalendar } from '../../../shared/calendar'
import { validateItem } from '../../../shared/planner'
import type { Val } from '../../utils/platform-types'

// Imports an iCal file into the account in one request instead of one per lesson.
/**
 * Merge a one-off iCal upload into the notebook. Reimport matches existing occurrences, respects
 * deletions and skips lessons managed by a linked school.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  await requireSubscription(event, email)
  await limit(event, 'import-calendar:' + email, 20, 600_000)
  const text = event.context.input?.calendar
  if (typeof text !== 'string' || !text) {
    problem(400, 'Choisissez un fichier iCal.')
  }
  if (new TextEncoder().encode(text).length > calendarLimit) {
    problem(413, 'Ce calendrier dépasse 1,5 Mo.')
  }
  const lessons = await readCalendar(text, { timezone: instanceConfig(event).calendar.timezone }).catch(() =>
    problem(422, 'Ce calendrier iCal est illisible ou dépasse les limites du serveur.')
  )
  const db = await database(event)
  const saved = await listItems(db, email)
  const existing = new Map(saved.map(item => [item.id, item]))
  const changes: {
    sql: string
    args: Val[]
  }[] = []
  for (const lesson of matchCalendar(lessons, saved)) {
    const old = existing.get(lesson.id)
    // A linked school's subscription owns its lessons.
    if (old?.deleted || old?.data.schoolId || (!old && lesson.data.sourceCalendarKind === 'excluded')) {
      continue
    }
    const data = mergeLesson(old?.data, lesson.data)
    const json = JSON.stringify(data)
    if (old && json === JSON.stringify(old.data)) {
      continue
    }
    const message = validateItem(data)
    if (message) {
      problem(422, message)
    }
    changes.push(
      old
        ? {
            sql: 'UPDATE items SET data=?,revision=revision+1 WHERE email=? AND id=? AND revision=?',
            args: [json, email, old.id, old.revision]
          }
        : {
            sql: 'INSERT INTO items(email,id,revision,deleted,data) VALUES(?,?,1,0,?) ON CONFLICT DO NOTHING',
            args: [email, lesson.id, json]
          }
    )
  }
  for (let i = 0; i < changes.length; i += 64) {
    await db.batch(changes.slice(i, i + 64))
  }
  return { changed: changes.length }
})

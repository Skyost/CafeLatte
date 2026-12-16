import { isPronoteHost } from '../../shared/pronote-portal'
import type { H3Event } from 'h3'
import { database } from '#platform'
import {
  calendarLimit,
  calendarWindow,
  matchCalendar,
  mergeLesson,
  readCalendar,
  sourceUuid
} from '../../shared/calendar'
import type { ItemData } from '../../shared/planner'
import type { Val } from './platform-types'

function feedUrl(event: H3Event, raw: unknown) {
  let url: URL
  try {
    url = new URL(String(raw).replace(/^webcal:/i, 'https:'))
  }
  catch {
    problem(400, 'Adresse iCal invalide.')
  }
  if (
    url.protocol !== 'https:'
    || !isPronoteHost(url.hostname, instanceConfig(event).pronote.hosts)
    || url.port
    || url.username
    || url.password
    || url.href.length > 4096
  ) {
    problem(400, 'L’adresse doit utiliser HTTPS et un domaine PRONOTE autorisé par ce serveur.')
  }
  return url.href
}
/** Validate a school calendar URL and encrypt it for its owner. */
export function sealFeed(event: H3Event, email: string, raw: unknown) {
  return seal(event, 'ical', email, feedUrl(event, raw))
}
/** Fetch and parse a bounded iCalendar export from an allowed school host. */
export async function readTeacherFeed(event: H3Event, raw: string) {
  const url = feedUrl(event, raw)
  let text: string
  try {
    const response = await fetch(url, {
      redirect: 'manual',
      signal: AbortSignal.timeout(12_000),
      headers: {
        Accept: 'text/calendar'
      }
    })
    if (!response.ok) {
      throw new Error()
    }
    text = await limitedText(response.body, calendarLimit)
  }
  catch {
    problem(502, 'Le calendrier PRONOTE est indisponible. Vérifiez le lien d’abonnement.')
  }
  return readCalendar(text, { timezone: instanceConfig(event).calendar.timezone }).catch(() =>
    problem(422, 'Ce calendrier iCal est illisible ou dépasse les limites du serveur.')
  )
}
interface SchoolSource {
  identity: string
  portal: string
}
/** Open the stored feed URL and reconcile the teacher's current timetable. */
export async function syncFeed(event: H3Event, email: string, sealed: string, school?: SchoolSource) {
  return applyTeacherFeed(
    event,
    email,
    await readTeacherFeed(event, await unseal(event, 'ical', email, sealed)),
    school
  )
}
/** Merge imported occurrences into the account while preserving local lesson edits. */
export async function applyTeacherFeed(
  event: H3Event,
  email: string,
  imported: Awaited<ReturnType<typeof readTeacherFeed>>,
  school?: SchoolSource,
  adoptLegacy = false,
  window = calendarWindow()
) {
  const db = await database(event)
  const [reset] = await db.rows<{ last_cutoff: string | null }>('SELECT last_cutoff FROM school_year_reset WHERE id=1')
  if (reset?.last_cutoff) {
    const cutoff = Date.parse(reset.last_cutoff)
    imported = imported.filter(entry => Date.parse(entry.data.end || entry.data.start!) >= cutoff)
  }
  const originalIds = new Set(imported.map(i => i.id))
  const saved = (await listItems(db, email)).filter(
    i =>
      i.data.schoolId === school?.identity
      || (school && adoptLegacy && !i.data.schoolId && originalIds.has(i.id))
  )
  if (school) {
    imported = await Promise.all(
      imported.map(async entry => ({
        id: await sourceUuid(JSON.stringify([school.identity, entry.data.sourceId])),
        data: entry.data
      }))
    )
  }
  const existing = new Map(saved.map(item => [item.id, item]))
  const scope = school?.identity || ''
  const aliases = await db.rows<{ item_id: string, source_id: string }>(
    'SELECT item_id,source_id FROM feed_aliases WHERE email=? AND scope=?',
    email,
    scope
  )
  const prior = new Map(aliases.map(a => [a.source_id, a.item_id]))
  const latest = new Map(aliases.map(a => [a.item_id, a.source_id]))
  const entries = matchCalendar(
    imported.map((entry) => {
      const id = prior.get(entry.data.sourceId!)
      return id && existing.has(id) ? { ...entry, id } : entry
    }),
    saved
  )
  const active = new Set(entries.map(item => item.id))
  const changes: {
    sql: string
    args: Val[]
  }[] = []
  function save(id: string, data: ItemData) {
    const old = existing.get(id)
    if (old?.deleted || (old && JSON.stringify(data) === JSON.stringify(old.data))) {
      return
    }
    if (old) {
      changes.push({
        sql: 'UPDATE items SET data=?,revision=revision+1 WHERE email=? AND id=? AND revision=?',
        args: [JSON.stringify(data), email, id, old.revision]
      })
    }
    else {
      changes.push({
        sql: `INSERT INTO items(email,id,revision,deleted,data) SELECT ?,?,1,0,?
          WHERE NOT EXISTS(SELECT 1 FROM school_year_reset WHERE julianday(last_cutoff)>julianday(?)) ON CONFLICT DO NOTHING`,
        args: [email, id, JSON.stringify(data), data.end || data.start!]
      })
    }
  }
  const aliasChanges: typeof changes = []
  for (const item of entries) {
    const old = existing.get(item.id),
      external = item.data.sourceId!
    if (item.data.sourceCalendarKind === 'excluded') {
      if (old && old.data.sourceCalendarKind !== 'excluded') {
        save(old.id, { ...old.data, sourceCalendarKind: 'excluded' })
      }
      continue
    }
    if (latest.get(item.id) !== external) {
      aliasChanges.push({
        sql: `INSERT INTO feed_aliases(email,scope,item_id,source_id) SELECT ?,?,?,? WHERE EXISTS(SELECT 1 FROM items WHERE email=? AND id=? AND deleted=0)
          ON CONFLICT(email,scope,item_id) DO UPDATE SET source_id=excluded.source_id`,
        args: [email, scope, item.id, external, email, item.id]
      })
    }
    const incoming = old?.data.sourceId ? { ...item.data, sourceId: old.data.sourceId } : item.data
    save(item.id, {
      ...mergeLesson(old?.data, incoming, true),
      fromFeed: true,
      ...(school && { schoolId: school.identity, schoolPortal: school.portal })
    })
  }
  const { from, until } = window
  const missing: { id: string, data: ItemData }[] = []
  for (const item of existing.values()) {
    const start = Date.parse(item.data.start || '')
    if (item.deleted || active.has(item.id) || !item.data.fromFeed || !(start >= from && start <= until)) {
      continue
    }
    // Existing absences are classified on the first refresh after upgrading.
    if (item.data.sourceStatus !== 'absent' || item.data.hiddenByAbsence === undefined) {
      missing.push({ id: item.id, data: { ...item.data, sourceStatus: 'absent' } })
    }
  }
  await classifyAbsentLessons(db, email, missing)
  for (const { id, data } of missing) {
    save(id, data)
  }
  for (let i = 0; i < changes.length; i += 64) {
    await db.batch(changes.slice(i, i + 64))
  }
  for (let i = 0; i < aliasChanges.length; i += 64) {
    await db.batch(aliasChanges.slice(i, i + 64))
  }
  return changes.length
}

/**
 * PRONOTE issues a new encrypted export token when the same teacher signs in again.
 * Existing links predate the stable teacher ID. Confirm both provider identities and
 * their independently downloaded teaching schedules before adopting the old agenda.
 */
export async function sameTeacherExport(
  event: H3Event,
  email: string,
  old: {
    label: string
    url: string | null
  },
  label: string,
  feed: URL
) {
  if (!old.url) {
    return false
  }
  const previous = new URL(await unseal(event, 'ical', email, old.url))
  const folder = (url: URL) => url.pathname.replace(/[^/]*$/, '')
  if (previous.origin !== feed.origin || folder(previous) !== folder(feed)) {
    return false
  }
  if (previous.searchParams.get('icalsecurise') === feed.searchParams.get('icalsecurise')) {
    return true
  }
  const name = (value: string) => value.normalize('NFKC').trim().replace(/\s+/g, ' ').toLocaleLowerCase('fr')
  if (name(old.label) !== name(label)) {
    return false
  }
  const [a, b] = await Promise.all([readTeacherFeed(event, previous.href), readTeacherFeed(event, feed.href)])
  const slots = (rows: typeof a) =>
    rows
      .filter(i => i.data.sourceCalendarKind === 'lesson')
      .map(({ data: d }) => JSON.stringify([d.start, d.end, d.title, d.group || '', d.location || '']))
      .sort()
  const first = slots(a),
    second = slots(b)
  return first.length >= 3 && first.length === second.length && first.every((slot, index) => slot === second[index])
}

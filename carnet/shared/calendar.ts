import { sourceUuid } from './source-uuid.ts'
import { readFragment, webUrl } from './lesson-document.ts'
import ICAL from 'ical.js'
import { applyCalendarJournal, calendarJournal, timetableKind } from './pronote-calendar.ts'
import { Temporal } from '@js-temporal/polyfill'
import { timetableFields, type ItemData, type PlannerItem } from './planner.ts'
import { calendarHeading, timetableStatus } from './timetable-status.ts'

type CalTime = InstanceType<typeof ICAL.Time>
type CalEvent = InstanceType<typeof ICAL.Event>
interface CalendarOptions {
  now?: Date
  timezone?: string
}
/** A timetable occurrence ready to merge into the notebook. */
export interface ImportedLesson {
  /** Notebook identifier for this imported occurrence. */
  id: string
  /** Schedule and journal data extracted from the feed. */
  data: ItemData
}
/** Maximum accepted iCalendar input length. */
export const calendarLimit = 1_500_000
const day = 86400_000
/** Return the bounded import window as Unix timestamps in milliseconds. */
export function calendarWindow(now = new Date()) {
  return { from: +now - 120 * day, until: +now + 395 * day }
}
function timestamp(time: CalTime, zone: string) {
  if (time.zone && time.zone.tzid !== 'floating') {
    return time.toJSDate()
  }
  const { year, month, day, hour, minute, second } = time
  const zdt = Temporal.ZonedDateTime.from({
    year,
    month,
    day,
    hour,
    minute,
    second,
    timeZone: zone
  })
  return new Date(zdt.epochMilliseconds)
}
export { sourceUuid } from './source-uuid.ts'
/** Expand iCalendar occurrences, recurrence exceptions and school-local times within the import window. */
export async function readCalendar(text: string, options: CalendarOptions = {}): Promise<ImportedLesson[]> {
  if (text.length > calendarLimit) {
    throw new Error('Ce calendrier dépasse 1,5 Mo.')
  }
  const root = new ICAL.Component(ICAL.parse(text.replace(/^\uFEFF/, '')))
  if (root.name !== 'vcalendar') {
    throw new Error('Ce fichier doit être un calendrier iCal.')
  }
  const zone = String(root.getFirstPropertyValue('x-wr-timezone') || options.timezone || 'Europe/Paris')
  const { from, until } = calendarWindow(options.now)
  const components = root.getAllSubcomponents('vevent')
  if (components.length > 3000) {
    throw new Error('Ce calendrier contient trop de séances.')
  }
  const lessons = new Map<string, ItemData>()
  const exceptions = new Map<string, CalEvent[]>()
  const masters: CalEvent[] = []
  for (const component of components) {
    const event = new ICAL.Event(component, { exceptions: [] })
    if (!event.uid) {
      throw new Error('Une séance du calendrier n’a pas d’identifiant.')
    }
    if (event.isRecurrenceException()) {
      const group = exceptions.get(event.uid) || []
      group.push(event)
      exceptions.set(event.uid, group)
    }
    else {
      masters.push(event)
    }
  }
  let steps = 0
  function add(event: CalEvent, start: CalTime, end: CalTime, occurrence: CalTime | null, fallbackZone: string, master?: CalEvent) {
    const tz = String(event.component.getFirstProperty('dtstart')?.getParameter('tzid') || fallbackZone)
    const startDate = timestamp(start, tz)
    if (+startDate < from || +startDate > until) {
      return
    }
    const endZone = String(event.component.getFirstProperty('dtend')?.getParameter('tzid') || tz)
    const sourceId = JSON.stringify([event.uid, occurrence?.toString() || ''])
    const description = (event.description || '').slice(0, 16000)
    const metadata = (name: RegExp) =>
      description
        .split(/\r?\n/)
        .flatMap((line) => {
          const match = name.exec(line)
          return match?.[1]?.trim() ? [match[1].trim()] : []
        })
        .join(', ')
    const group = metadata(/^\s*groupes?\s*:\s*(.+)$/i) || metadata(/^\s*classes?\s*:\s*(.+)$/i)
    const summary = event.summary || master?.summary || 'Cours'
    const categorySource = event.component.hasProperty('categories') ? event.component : master?.component ?? event.component
    const categories = categorySource.getAllProperties('categories').flatMap(p => p.getValues().map(String))
    const calendarKind = timetableKind(event.uid, categories, summary)
    const heading = calendarKind === 'lesson'
      ? calendarHeading(summary, description, categories)
      : { title: summary, label: undefined }
    const originalZone = master ? fallbackZone : String(event.component.getFirstProperty('recurrence-id')?.getParameter('tzid') || fallbackZone)
    const moved = occurrence && +timestamp(occurrence, originalZone) !== +startDate
    const cancelled = String(event.component.getFirstPropertyValue('status')).toUpperCase() === 'CANCELLED'
    const sourceAttachments = event.component.getAllProperties('attach').flatMap((p) => {
      const url = String(p.getFirstValue() || '')
      if (!webUrl(url)) {
        return []
      }
      const label = String(p.getParameter('filename') || p.getParameter('x-filename') || new URL(url).pathname.split('/').pop() || 'Document')
      return [{ label: label.slice(0, 500), url }]
    })
    const alternate = event.component.getFirstPropertyValue('x-alt-desc')
    if (calendarKind === 'lesson' && typeof alternate === 'string') {
      const attachments = calendarJournal(description)?.attachments ?? readFragment(description).attachments
      const mentioned = new Set(attachments.map(a => a.label))
      for (const link of readFragment(alternate.slice(0, 32000)).attachments) {
        if (link.url && mentioned.has(link.label) && !sourceAttachments.some(a => a.url === link.url)) {
          sourceAttachments.push({ label: link.label, url: link.url })
        }
      }
    }
    lessons.set(sourceId, {
      ...(sourceAttachments.length && { sourceAttachments }),
      ...(group && { group }),
      kind: calendarKind === 'council' ? 'council' : 'lesson',
      ...(calendarKind !== 'unknown' && { sourceCalendarKind: calendarKind }),
      sourceId,
      title: heading.title.slice(0, 300),
      start: startDate.toISOString(),
      end: timestamp(end, endZone).toISOString(),
      location: (event.location || '').slice(0, 1000),
      sourceDescription: description,
      ...timetableStatus(heading.label || (moved && !cancelled ? 'Cours déplacé' : undefined), cancelled)
    })
    if (lessons.size > 2000) {
      throw new Error('Le nombre de séances dépasse la limite de cet import.')
    }
  }
  for (const master of masters) {
    if (!master.component.hasProperty('dtstart')) {
      throw new Error('Une séance du calendrier n’a pas de date.')
    }
    for (const exception of exceptions.get(master.uid) || []) {
      // A cancellation may consist only of the series UID and the original time slot.
      if (!exception.component.hasProperty('dtstart') && exception.component.getFirstPropertyValue('status') === 'CANCELLED') {
        exception.startDate = exception.recurrenceId
        exception.duration = master.duration
      }
      master.relateException(exception)
    }
    exceptions.delete(master.uid)
    if (!master.isRecurring()) {
      add(master, master.startDate, master.endDate, null, zone)
      continue
    }
    const rule = master.component.getFirstPropertyValue('rrule')
    if (rule && rule instanceof ICAL.Recur && !['DAILY', 'WEEKLY', 'MONTHLY', 'YEARLY'].includes(rule.freq)) {
      throw new Error('La fréquence de cette série de cours est trop élevée.')
    }
    const recurringZone = String(master.component.getFirstProperty('dtstart')?.getParameter('tzid') || zone)
    const iterator = master.iterator()
    for (let time = iterator.next(); time; time = iterator.next()) {
      if (++steps > 20000) {
        throw new Error('Ce calendrier dépasse la limite de récurrences.')
      }
      if (+timestamp(time, recurringZone) > until) {
        break
      }
      const detail = master.getOccurrenceDetails(time)
      add(detail.item, detail.startDate, detail.endDate, time, recurringZone, master)
    }
  }
  for (const group of exceptions.values()) {
    for (const event of group) {
      if (!event.component.hasProperty('dtstart')) {
        if (event.component.getFirstPropertyValue('status') !== 'CANCELLED') {
          continue
        }
        const tz = String(event.component.getFirstProperty('recurrence-id')?.getParameter('tzid') || zone)
        add(event, event.recurrenceId, event.recurrenceId, event.recurrenceId, tz)
      }
      else {
        add(event, event.startDate, event.endDate, event.recurrenceId, zone)
      }
    }
  }
  return Promise.all(Array.from(lessons, async ([key, data]) => ({ id: await sourceUuid(key), data })))
}
/**
 * A teacher can open a journal entry before subscribing to its timetable.
 * Keep the course ID used by the journal and by offline mobile changes.
 */
export function matchCalendar(entries: ImportedLesson[], saved: PlannerItem[]) {
  const byId = new Map(saved.map(row => [row.id, row]))
  const canonical = (id: string) => {
    const other = byId.get(id)?.data.supersededBy
    return typeof other === 'string' && byId.has(other) ? other : id
  }
  // Some PRONOTE servers regenerate every UID on each export.
  const slots = (d: Partial<ItemData>) => {
    // Prefer the same notice when a cancelled lesson overlaps its replacement.
    // Older snapshots still have that notice in the title.
    const { title, label } = d.sourceCalendarKind === 'lesson' && !d.sourceStatusLabel
      ? calendarHeading(d.title || '', String(d.sourceDescription || ''))
      : { title: d.title, label: d.sourceStatusLabel }
    return [JSON.stringify([d.start, d.end, title, label || d.sourceStatus]), JSON.stringify([d.start, d.end, title])]
  }
  const previousSlots = new Map<string, string[]>()
  const incomingSlots = new Map<string, number>()
  for (const entry of entries) {
    for (const key of slots(entry.data)) {
      incomingSlots.set(key, (incomingSlots.get(key) || 0) + 1)
    }
  }
  for (const row of saved) {
    if (!row.data.fromFeed || row.data.supersededBy) {
      continue
    }
    for (const key of slots((row.data.sourceSnapshot as ItemData) || row.data)) {
      previousSlots.set(key, [...(previousSlots.get(key) || []), row.id])
    }
  }
  const sources = new Map(saved.filter(row => row.data.sourceId).map(row => [row.data.sourceId, row.id]))
  const norm = (title: string) =>
    title
      .normalize('NFKD')
      .replace(/\p{M}/gu, '')
      .toLocaleLowerCase('fr')
      .replace(/[^\p{L}\p{N}]+/gu, ' ')
      .trim()
  const unlinked = new Map<number, PlannerItem[]>()
  for (const row of saved) {
    if (
      row.deleted
      || row.data.kind !== 'lesson'
      || row.data.sourceId
      || typeof row.data.teacherSubject !== 'string'
    ) {
      continue
    }
    const start = Date.parse(row.data.start || '')
    const matches = unlinked.get(start) || []
    matches.push(row)
    unlinked.set(start, matches)
  }
  const counts = new Map<number, number>()
  for (const entry of entries) {
    const start = Date.parse(entry.data.start!)
    counts.set(start, (counts.get(start) || 0) + 1)
  }
  const identities = entries.map((entry) => {
    const id = byId.has(entry.id) ? entry.id : sources.get(entry.data.sourceId)
    return id ? canonical(id) : undefined
  })
  const claimed = new Set(identities.filter(Boolean))
  return entries.map((entry, index) => {
    if (identities[index]) {
      return { ...entry, id: identities[index]! }
    }
    for (const key of slots(entry.data)) {
      const previous = previousSlots.get(key)
      if (incomingSlots.get(key) === 1 && previous?.length === 1 && !claimed.has(previous[0]!)) {
        return { ...entry, id: previous[0]! }
      }
    }
    const start = Date.parse(entry.data.start!),
      course = unlinked.get(start)
    if (counts.get(start) !== 1 || course?.length !== 1) {
      return entry
    }
    const row = course[0]!
    const subject = norm(row.data.teacherSubject as string)
    if (!subject || !(' ' + norm(entry.data.title) + ' ').includes(' ' + subject + ' ')) {
      return entry
    }
    return { ...entry, id: row.id }
  })
}
/** Merge a refreshed occurrence with the stored item while retaining local changes. */
export function mergeLesson(existing: ItemData | undefined, incoming: ItemData, fromPronote = false): ItemData {
  if (!existing) {
    const data = { ...incoming, sourceSnapshot: incoming }
    if (incoming.kind === 'lesson' && incoming.sourceCalendarKind !== 'excluded') {
      applyCalendarJournal(data, undefined, incoming)
    }
    return data
  }
  const previous = existing.sourceSnapshot as Partial<ItemData> | undefined
  const merged: ItemData = {
    ...existing,
    sourceId: incoming.sourceId,
    sourceStatus: incoming.sourceStatus,
    sourceSnapshot: incoming
  }
  // Only a new timetable observation can end an absence. Keep any manual visibility choice.
  delete merged.hiddenByAbsence
  if (incoming.sourceStatusLabel) {
    merged.sourceStatusLabel = incoming.sourceStatusLabel
  }
  else {
    delete merged.sourceStatusLabel
  }
  for (const key of [...timetableFields, 'sourceDescription'] as const) {
    if (!fromPronote && (previous?.[key] === incoming[key]
      || (key === 'group' && existing.group && existing.group !== previous?.group))) {
      continue
    }
    if (incoming[key] === undefined) {
      Reflect.deleteProperty(merged, key)
    }
    else {
      Object.assign(merged, { [key]: incoming[key] })
    }
  }
  if (incoming.sourceCalendarKind) {
    merged.sourceCalendarKind = incoming.sourceCalendarKind
    if (incoming.sourceCalendarKind === 'council') {
      merged.kind = 'council'
    }
  }
  if (incoming.kind === 'lesson' && incoming.sourceCalendarKind !== 'excluded') {
    applyCalendarJournal(merged, existing, incoming)
  }
  return merged
}

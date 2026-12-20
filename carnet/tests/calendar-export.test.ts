import test from 'node:test'
import assert from 'node:assert/strict'
import ICAL from 'ical.js'
import { calendarEventLinks, calendarSubscriptionLinks, exportCalendar } from '../shared/calendar-export.ts'
import type { PlannerItem } from '../shared/planner.ts'

const origin = 'https://carnet.example.org'
const lesson: PlannerItem = {
  id: 'fa4528d8-6ab1-4364-8fee-610326850ed9', revision: 3, deleted: false,
  data: {
    kind: 'lesson', title: 'Mathématiques - 4ᵉ A', group: '4ᵉ A', location: 'Salle 2, bât. B',
    start: '2026-03-29T01:30:00+01:00', end: '2026-03-29T03:30:00+02:00', reminderMinutes: 15,
    content: 'Confidentiel', homework: 'Confidentiel', lessonTitle: 'Confidentiel', schoolPortal: 'Confidentiel'
  }
}

test('fichier iCalendar relu par ical.js, fuseau, rappel, lien de fiche et champs privés', () => {
  const file = exportCalendar([lesson], origin)
  assert.doesNotMatch(file, /Confidentiel/)
  assert.ok(file.endsWith('END:VCALENDAR\r\n'))
  const calendar = new ICAL.Component(ICAL.parse(file))
  const event = calendar.getFirstSubcomponent('vevent')!
  const parsed = new ICAL.Event(event)
  assert.equal(parsed.summary, 'Mathématiques · 4ᵉ A')
  assert.equal(parsed.location, 'Salle 2, bât. B')
  assert.equal(parsed.startDate.toString(), '2026-03-29T00:30:00Z')
  assert.equal(parsed.endDate.toString(), '2026-03-29T01:30:00Z')
  assert.equal(parsed.uid, lesson.id + '@carnet.example.org')
  assert.equal(parsed.sequence, 3)
  assert.equal(event.getFirstPropertyValue('url'), origin + '/carnet?evenement=' + lesson.id)
  assert.equal(event.getFirstSubcomponent('valarm')!.getFirstPropertyValue('trigger')!.toString(), '-PT15M')
})

test('liens Google et Outlook, horaires UTC, caractères protégés et champs privés', () => {
  const item = { ...lesson, data: { ...lesson.data, group: '4ᵉ A & B + C' } }
  const links = calendarEventLinks(item, origin)
  const google = new URL(links.google), outlook = new URL(links.outlook)
  const url = origin + '/carnet?evenement=' + lesson.id
  for (const link of Object.values(links)) {
    assert.doesNotMatch(link, /Confidentiel|\+/)
  }
  assert.equal(google.origin + google.pathname, 'https://calendar.google.com/calendar/render')
  assert.equal(google.searchParams.get('action'), 'TEMPLATE')
  assert.equal(google.searchParams.get('dates'), '20260329T003000Z/20260329T013000Z')
  assert.equal(outlook.origin + outlook.pathname, 'https://outlook.live.com/calendar/0/deeplink/compose')
  assert.equal(outlook.searchParams.get('startdt'), '2026-03-29T00:30:00.000Z')
  assert.equal(outlook.searchParams.get('enddt'), '2026-03-29T01:30:00.000Z')
  assert.match(google.searchParams.get('text')!, / · 4ᵉ A & B \+ C$/)
  assert.equal(outlook.searchParams.get('subject'), google.searchParams.get('text'))
  for (const [link, details] of [[google, 'details'], [outlook, 'body']] as const) {
    assert.equal(link.searchParams.get('location'), 'Salle 2, bât. B')
    assert.ok(link.searchParams.get(details)!.endsWith(url))
  }
  const task = calendarEventLinks({ ...lesson, data: { kind: 'task', title: 'Copies', start: lesson.data.start } }, origin)
  assert.equal(new URL(task.google).searchParams.get('dates'), '20260329T003000Z/20260329T003000Z')
})

test('liens d’abonnement vers l’application, Google et Outlook', () => {
  const feed = origin + '/api/calendar.ics?key=a.b'
  const links = calendarSubscriptionLinks(feed)
  assert.equal(links.app, 'webcal://carnet.example.org/api/calendar.ics?key=a.b')
  assert.equal(new URL(links.google).searchParams.get('cid'), links.app)
  assert.equal(new URL(links.outlook).searchParams.get('url'), feed)
})

test('propriétés protégées, pliage UTF-8 et alarme à l’heure prévue', () => {
  const title = 'Été 🎓'.repeat(30) + ',;\\\r\nEND:VEVENT\rBEGIN:VEVENT'
  const file = exportCalendar([{ ...lesson, data: { kind: 'task', start: lesson.data.start, title, reminderMinutes: 0 } }], origin)
  for (const line of file.split('\r\n')) {
    assert.ok(Buffer.byteLength(line) <= 75)
  }
  assert.doesNotMatch(file, /DTEND|�/)
  assert.match(file, /TRIGGER:PT0S/)
  const entries = new ICAL.Component(ICAL.parse(file)).getAllSubcomponents('vevent')
  assert.equal(entries.length, 1)
  assert.equal(new ICAL.Event(entries[0]!).summary, title.replace(/\r\n?/g, '\n'))
})

test('les suppressions, annulations, tâches terminées, notes et fiches sans date restent hors du flux', () => {
  const file = exportCalendar([
    { ...lesson, deleted: true },
    ...['cancelled', 'absent'].map(sourceStatus => ({ ...lesson, data: { ...lesson.data, sourceStatus } })),
    { ...lesson, data: { ...lesson.data, kind: 'task', done: true } },
    { ...lesson, data: { ...lesson.data, kind: 'note' } },
    { ...lesson, data: { kind: 'task', title: 'À faire' } }
  ], origin)
  assert.doesNotMatch(file, /VEVENT|VALARM/)
  for (const kind of ['meeting', 'council', 'task'] as const) {
    const event = exportCalendar([{ ...lesson, data: { kind, title: 'Conseil', start: lesson.data.start } }], origin)
    assert.match(event, /SUMMARY:Conseil/)
    assert.doesNotMatch(event, /VALARM/)
  }
})

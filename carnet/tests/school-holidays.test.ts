import assert from 'node:assert/strict'
import test from 'node:test'
import { holidayAt, holidayQuery, readHolidays } from '../shared/school-holidays.ts'

test('les vacances des élèves sont lues une fois par période et sans les dates des enseignants', () => {
  const noel = { description: 'Vacances de Noël', start_date: '2026-12-18T23:00:00+00:00', end_date: '2027-01-03T23:00:00+00:00', population: '-' }
  const holidays = readHolidays([
    noel,
    { ...noel },
    { description: 'Vacances d’Été', start_date: '2027-07-02T22:00:00+00:00', end_date: '2027-08-31T22:00:00+00:00', population: 'Enseignants' },
    { description: 'Vacances d’Été', start_date: '2027-07-02T22:00:00+00:00', end_date: '2027-09-01T22:00:00+00:00', population: 'Élèves' },
    { description: 'Début des vacances', start_date: '2027-07-02T22:00:00+00:00', end_date: '2027-07-02T22:00:00+00:00', population: '-' },
    'illisible'
  ])
  assert.deepEqual(holidays.map(h => h.name), ['Vacances de Noël', 'Vacances d’Été'])
  assert.equal(holidays[1]!.end, '2027-09-01T22:00:00.000Z')
})

test('un cours est en vacances du samedi du départ jusqu’à la reprise du lundi', () => {
  const holidays = readHolidays([{ description: 'Vacances de Noël', start_date: '2026-12-18T23:00:00+00:00', end_date: '2027-01-03T23:00:00+00:00', population: '-' }])
  assert.equal(holidayAt('2026-12-18T08:00:00+01:00', holidays), undefined)
  assert.equal(holidayAt('2026-12-24T08:00:00+01:00', holidays)?.name, 'Vacances de Noël')
  assert.equal(holidayAt('2027-01-04T08:00:00+01:00', holidays), undefined)
})

test('la requête ne demande que la zone choisie, regroupée par période', () => {
  const url = new URL(holidayQuery('Zone B', new Date('2026-11-26T12:00:00Z')))
  assert.equal(url.hostname, 'data.education.gouv.fr')
  assert.match(url.searchParams.get('where')!, /^zones="Zone B" and end_date >= date'2025-/)
  assert.ok(url.searchParams.get('group_by'))
})

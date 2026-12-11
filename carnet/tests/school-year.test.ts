import assert from 'node:assert/strict'
import { DatabaseSync } from 'node:sqlite'
import test from 'node:test'
import { revisions } from '../server/database/schema.ts'
import { deleteDiscardedFiles, pruneUnreferencedFiles } from '../server/utils/file-retention.ts'
import type { Database, Val } from '../server/utils/platform-types.ts'
import { resetSchoolYear, schoolYearSchedule } from '../server/utils/school-year.ts'

function notebook() {
  const sql = new DatabaseSync(':memory:')
  for (const migration of revisions) {
    sql.exec(migration.sql)
  }
  const db: Database = {
    async rows<T>(query: string, ...args: Val[]) { return sql.prepare(query).all(...args) as T[] },
    async run(query, ...args) { sql.prepare(query).run(...args) },
    async batch(statements) {
      sql.exec('BEGIN')
      try {
        for (const statement of statements) {
          sql.prepare(statement.sql).run(...statement.args)
        }
        sql.exec('COMMIT')
      }
      catch (issue) {
        sql.exec('ROLLBACK')
        throw issue
      }
    }
  }
  return { db, sql }
}
const enabled = { annualReset: true, calendar: { timezone: 'Europe/Paris' } }
const disabled = { ...enabled, annualReset: false }
const noticeStart = Date.parse('2027-06-01T00:00:00+02:00')
const midnight = Date.parse('2027-08-30T00:00:00+02:00')

test('Only show the notice from June 1 until August 30 at local midnight', () => {
  const montreal = { ...enabled, calendar: { timezone: 'America/Toronto' } }
  assert.equal(schoolYearSchedule(noticeStart - 1, enabled).noticeDate, null)
  assert.equal(schoolYearSchedule(noticeStart, enabled).noticeDate, '2027-08-30')
  assert.equal(schoolYearSchedule(noticeStart, montreal).noticeDate, null)
  assert.equal(schoolYearSchedule(midnight - 1, enabled).noticeDate, '2027-08-30')
  assert.equal(schoolYearSchedule(midnight, enabled).noticeDate, null)
  assert.equal(schoolYearSchedule(midnight, montreal).noticeDate, '2027-08-30')
  assert.equal(schoolYearSchedule(Date.parse('2028-01-15T12:00Z'), enabled).noticeDate, null)
  assert.equal(schoolYearSchedule(Date.parse('2028-06-01T12:00Z'), enabled).noticeDate, '2028-08-30')
  assert.equal(schoolYearSchedule(noticeStart, disabled).noticeDate, null)
})

test('First start, opting out and re-enabling respect the instance calendar', async () => {
  const { db, sql } = notebook()
  try {
    await resetSchoolYear(db, midnight, enabled)
    assert.equal(sql.prepare('SELECT due FROM school_year_reset').get()?.due, '2028-08-30')
    await resetSchoolYear(db, midnight, disabled)
    assert.equal(sql.prepare('SELECT due FROM school_year_reset').get(), undefined)
    await resetSchoolYear(db, midnight + 86400000, enabled)
    assert.equal(sql.prepare('SELECT last_cutoff FROM school_year_reset').get()?.last_cutoff, null)
  }
  finally { sql.close() }
})

test('A bounded reset resumes the same deadline without processing expired entries twice', async () => {
  const { db, sql } = notebook()
  try {
    sql.exec(`WITH RECURSIVE n(i) AS (VALUES(1) UNION ALL SELECT i+1 FROM n WHERE i<501)
      INSERT INTO items(email,id,revision,data)
      SELECT 'a@example.invalid','lesson-'||i,1,'{"kind":"lesson","title":"Maths","start":"2027-05-01T10:00:00Z"}' FROM n`)
    const state = sql.prepare('SELECT due FROM school_year_reset')
    const changed = sql.prepare('SELECT count(*) AS n FROM items WHERE deleted=1 AND revision=2')
    await resetSchoolYear(db, noticeStart, enabled)
    await resetSchoolYear(db, midnight, enabled, 0)
    assert.equal(changed.get()?.n, 500)
    assert.equal(state.get()?.due, '2027-08-30')
    await resetSchoolYear(db, midnight + 1000, enabled)
    assert.equal(changed.get()?.n, 501)
    assert.equal(state.get()?.due, '2028-08-30')
  }
  finally { sql.close() }
})

test('Reset propagates deletions, preserves the library and rentrée, and retries orphan file deletion', async () => {
  const { db, sql } = notebook()
  try {
    const email = 'a@example.invalid'
    const old = '2027-08-29T23:59:59+02:00', next = '2027-08-30T00:00:00+02:00'
    const add = (id: string, data: object, owner = email) => sql.prepare('INSERT INTO items(email,id,revision,data) VALUES(?,?,1,?)').run(owner, id, JSON.stringify({ title: id, ...data }))
    for (const kind of ['lesson', 'meeting', 'task', 'council']) {
      add(kind, { kind, start: old, attachments: [{ fileId: 'old' }] })
    }
    add('new-term', { kind: 'lesson', start: next, courseId: 'course' })
    add('august-31', { kind: 'task', start: '2027-08-31T10:00:00+02:00' })
    add('crossing', { kind: 'meeting', start: old, end: next })
    add('undated', { kind: 'task' })
    for (const kind of ['board', 'note', 'link', 'courseLevel', 'courseChapter', 'courseClass']) {
      add(kind, { kind })
    }
    add('course', { kind: 'course', assignments: [{ attachments: [{ fileId: 'keep' }] }] })
    add('same-id', { kind: 'note', attachments: [{ fileId: 'old' }] }, 'b@example.invalid')
    for (const [owner, id, key] of [[email, 'old', 'old-a'], [email, 'keep', 'keep'], ['b@example.invalid', 'old', 'keep-b']] as const) {
      sql.prepare('INSERT INTO lesson_files VALUES(?,?,?,2,0)').run(owner, id, key)
    }
    sql.prepare('INSERT INTO journal_pairs VALUES(?,?,?)').run(email, 'date', 'lesson')
    const cursor = sql.prepare('SELECT max(sequence) AS value FROM item_changes').get()!.value
    await resetSchoolYear(db, noticeStart, enabled)
    await resetSchoolYear(db, midnight - 1, enabled)
    assert.equal(sql.prepare('SELECT revision FROM items WHERE id=?').get('lesson')?.revision, 1)
    await resetSchoolYear(db, midnight + 86400000, enabled)
    const changes = sql.prepare('SELECT i.id,i.deleted,i.data FROM item_changes c JOIN items i USING(email,id) WHERE c.sequence>? ORDER BY i.id').all(cursor!)
    assert.deepEqual(changes.map(r => r.id), ['council', 'lesson', 'meeting', 'task'])
    assert.ok(changes.every(r => r.deleted === 1 && JSON.parse(String(r.data)).annualReset === true && !String(r.data).includes('attachments')))
    assert.equal(sql.prepare('SELECT * FROM journal_pairs').get(), undefined)
    const fail = async () => {
      throw Error('Storage unavailable')
    }
    await pruneUnreferencedFiles(db, midnight, 24, 'b@example.invalid')
    assert.equal(sql.prepare('SELECT object_key FROM discarded_files').get(), undefined)
    await pruneUnreferencedFiles(db, midnight, 24)
    await assert.rejects(deleteDiscardedFiles(db, fail), /Storage unavailable/)
    assert.equal(sql.prepare('SELECT object_key FROM discarded_files').get()?.object_key, 'old-a')
    const removed: string[] = []
    await deleteDiscardedFiles(db, async (keys) => {
      removed.push(...keys)
    })
    assert.deepEqual(removed, ['old-a'])
    assert.deepEqual(sql.prepare('SELECT object_key FROM lesson_files ORDER BY object_key').all().map(r => r.object_key), ['keep', 'keep-b'])
    await resetSchoolYear(db, midnight + 2 * 86400000, enabled)
    assert.equal(sql.prepare('SELECT revision FROM items WHERE id=?').get('lesson')?.revision, 2)
  }
  finally { sql.close() }
})

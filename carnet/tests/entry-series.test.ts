import test from 'node:test'
import assert from 'node:assert/strict'
import { planSeries, resumeSeries } from '../app/utils/entry-series.ts'
import type { ItemData, PlannerItem } from '../shared/planner.ts'

const lesson = (day: number): ItemData => ({
  kind: 'lesson', title: 'Maths', start: new Date(2026, 8, day, 8).toISOString(), end: new Date(2026, 8, day, 9).toISOString()
})
const first = { ...lesson(1), content: 'Triangles', group: '5e A', reminderMinutes: 10 }
const following = [lesson(8), lesson(15), lesson(22)]

test('la reprise après une erreur 503 ne renvoie que les occurrences manquantes', async () => {
  const saved: PlannerItem[] = []
  const create = async (data: ItemData, id: string, base: number) => {
    assert.equal(base, 0)
    assert.ok(!saved.some(row => row.id === id))
    const row = { id, data, revision: 1, deleted: false }
    saved.push(row)
    return row
  }
  const plan = await planSeries('draft', first, following)
  await assert.rejects(resumeSeries(plan, [], async (...args) => {
    if (saved.length === 2) {
      throw Error('503')
    }
    return create(...args)
  }, () => {}), /503/)
  const retry = await planSeries('draft', first, following)
  assert.deepEqual(retry, plan)
  const result = await resumeSeries(retry, saved, create, () => {})
  assert.equal(result.data.content, 'Triangles')
  assert.equal(saved.length, 4)
  assert.equal(saved[1]!.data.group, '5e A')
  assert.equal(saved[1]!.data.content, undefined)
  assert.equal(saved[1]!.data.reminderMinutes, 10)
})

test('une nouvelle série est distincte et un changement de carnet interrompt la reprise', async () => {
  const plan = await planSeries('draft', first, following)
  const another = await planSeries('other', first, following)
  assert.notEqual(another[1]!.id, plan[1]!.id)
  let writes = 0
  await assert.rejects(resumeSeries(plan, [], async (data, id) => {
    writes++
    return { data, id, revision: 1, deleted: false }
  }, () => {
    if (writes > 0) {
      throw Error('Carnet fermé')
    }
  }), /Carnet fermé/)
  assert.equal(writes, 1)
})

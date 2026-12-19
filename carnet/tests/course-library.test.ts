import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import test from 'node:test'
import { collectCourse, courseGroups, courseSessions, hasReusableContent, importedCourseId, levelRows, matchingCourse, orderedCourses } from '../shared/course-library.ts'
import { archiveFiles, portable, validateArchiveItems } from '../shared/notebook-archive.ts'
import { validateItem, type ItemData, type PlannerItem } from '../shared/planner.ts'

function row(data: ItemData): PlannerItem {
  return { id: randomUUID(), data, revision: 1, deleted: false }
}

test('Reusable courses have no date; the shelf keeps its order when agenda occurrences change', () => {
  const unscheduled = row({ kind: 'course', title: 'Angles' })
  const course = row({ kind: 'course', title: 'Fractions' })
  const lesson = row({ kind: 'lesson', title: 'Maths', group: '6e 1', start: '2026-09-10T08:00:00+02:00', courseId: course.id })
  const second = row({ ...lesson.data, group: '6e 2', start: '2026-09-14T08:00:00+02:00' })
  const agendaOnly = row({ ...lesson.data, courseId: undefined })
  const rows = [second, unscheduled, agendaOnly, course, lesson]
  assert.equal(validateItem(unscheduled.data), undefined)
  assert.deepEqual(orderedCourses(rows).map(r => r.id), [unscheduled.id, course.id])
  assert.deepEqual(courseSessions(rows).get(course.id)?.map(s => s.id), [lesson.id, second.id])
  assert.deepEqual(levelRows(rows).map(s => s.id), [unscheduled.id, course.id])
  lesson.deleted = true
  delete second.data.courseId
  assert.deepEqual(orderedCourses(rows).map(r => r.id), [unscheduled.id, course.id])
  assert.equal(courseSessions(rows).size, 0)
})

test('The shelf is grouped by level, then by chapter, with unclassified plans last', () => {
  const sixth = row({ kind: 'courseLevel', title: '6e' }), fifth = row({ kind: 'courseLevel', title: '5e' })
  const chapter = row({ kind: 'courseChapter', title: 'Géométrie', levelId: sixth.id })
  const course = (title: string, data: Partial<ItemData> = {}) => row({ kind: 'course', title, ...data })
  const rows = [sixth, fifth, chapter, course('Accueil'), course('Bilan', { levelId: sixth.id }),
    course('Symétrie', { levelId: sixth.id, chapterId: chapter.id }), course('Volumes', { levelId: fifth.id })]
  const titles = (levelId?: string) => courseGroups(rows, levelId).map(g => [g.title, ...g.courses.map(c => c.data.title)])
  assert.deepEqual(titles(), [['5e', 'Volumes'], ['6e', 'Symétrie', 'Bilan'], ['', 'Accueil']])
  assert.deepEqual(titles(sixth.id), [['Géométrie', 'Symétrie'], ['', 'Bilan']])
})

test('Only lessons holding content or homework are offered to the library', () => {
  const slot: ItemData = { kind: 'lesson', title: 'Maths', start: '2026-09-10T08:00:00+02:00' }
  assert.equal(hasReusableContent(slot), false)
  assert.equal(hasReusableContent({ ...slot, content: ' ' }), false)
  assert.equal(hasReusableContent({ ...slot, lessonTitle: 'Angles' }), true)
  assert.equal(hasReusableContent({ ...slot, homework: 'Exercice 4' }), true)
  assert.equal(hasReusableContent({ ...slot, kind: 'meeting', content: 'Ordre du jour' }), false)
})

test('Explicit imports detach all PRONOTE files, preserve content types and avoid ambiguous duplicates', async () => {
  const level = row({ kind: 'courseLevel', title: 'Sixième' })
  const fileId = 'c'.repeat(64)
  const schoolFile = { providerName: 'PJ', label: 'Consigne.pdf' }
  const source = row({ kind: 'lesson', title: 'Maths', lessonTitle: 'Partager', content: 'Plier la bande.', plannedCategory: 'Cours',
    attachments: [schoolFile], additionalContents: [{ title: 'Manipuler', ops: [{ insert: 'Tracer.\n' }], plannedCategory: 'TP', attachments: [schoolFile] }],
    assignments: [{ text: 'Justifier.', due: '2026-09-18', attachments: [schoolFile] }] })
  let downloads = 0
  const course = await collectCourse(source.data, level.id, async (f) => {
    downloads++
    return { label: f.label, fileId }
  })
  assert.equal(downloads, 3)
  assert.equal(validateItem(course), undefined)
  assert.deepEqual(course.assignments, [{ text: 'Justifier.', attachments: [{ label: 'Consigne.pdf', fileId }] }])
  assert.equal(course.additionalContents?.[0]?.plannedCategory, 'TP')
  assert.equal(course.start, undefined)
  const stored = row(course)
  assert.equal(matchingCourse([stored], course)?.id, stored.id)
  assert.equal(matchingCourse([stored], { ...course, content: 'Autre fiche' }), undefined)
  assert.equal(matchingCourse([stored, row(course)], course), undefined)
  const empty = { kind: 'course', title: 'Maths' } as const
  assert.equal(matchingCourse([row(empty)], empty), undefined)
  assert.equal(await importedCourseId(source.id), await importedCourseId(source.id))
  assert.deepEqual([...archiveFiles([stored])], [fileId])
  validateArchiveItems([{ id: stored.id, data: portable(stored.data) }])
  assert.throws(() => validateArchiveItems([{ id: stored.id, data: { ...course, attachments: [schoolFile] } }]))
  await assert.rejects(collectCourse(source.data, level.id, async () => {
    throw Error('Indisponible')
  }), /Indisponible/)
})

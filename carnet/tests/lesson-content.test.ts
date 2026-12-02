import assert from 'node:assert/strict'
import test from 'node:test'
import { hasLessonContent } from '../shared/journal-blocks.ts'
import { plainDocument } from '../shared/lesson-document.ts'

test('une séance est complétée par un titre, un texte ou un document, dans n’importe quel bloc', () => {
  assert.equal(hasLessonContent({ kind: 'lesson', title: 'Mathématiques' }), false)
  assert.equal(hasLessonContent({ kind: 'lesson', content: '  \n' }), false)
  assert.equal(hasLessonContent({ kind: 'lesson', lessonTitle: 'Fractions' }), true)
  assert.equal(hasLessonContent({ kind: 'lesson', content: 'Exercices 1 à 4' }), true)
  assert.equal(hasLessonContent({ kind: 'lesson', attachments: [{ name: 'fiche.pdf' }] as never }), true)
  assert.equal(hasLessonContent({ kind: 'lesson', additionalContents: [{ title: '', ops: plainDocument('Correction'), attachments: [] }] }), true)
  assert.equal(hasLessonContent({ kind: 'lesson', additionalContents: [{ title: '', ops: plainDocument(''), attachments: [{ name: 'fiche.pdf' }] as never }] }), true)
  assert.equal(hasLessonContent({ kind: 'meeting', content: 'Ordre du jour' }), false)
})

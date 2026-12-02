import assert from 'node:assert/strict'
import test from 'node:test'
import { assignmentDue, hasLessonContent } from '../shared/journal-blocks.ts'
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

test('une échéance s’affiche de la même façon quel que soit l’éditeur qui l’a enregistrée', () => {
  assert.equal(assignmentDue('2026-12-03'), 'jeudi 3 décembre')
  assert.equal(assignmentDue('03/12/2026'), 'jeudi 3 décembre')
  assert.equal(assignmentDue('3/12/2026'), 'jeudi 3 décembre')
  assert.equal(assignmentDue('lundi prochain'), 'lundi prochain')
  assert.equal(assignmentDue('31/02/2026'), '31/02/2026')
  assert.equal(assignmentDue(''), undefined)
  assert.equal(assignmentDue(), undefined)
})

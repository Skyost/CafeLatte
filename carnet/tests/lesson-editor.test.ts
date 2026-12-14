import assert from 'node:assert/strict'
import test from 'node:test'
import { lessonDoc, lessonOps } from '../app/utils/lesson-editor.ts'
import { documentHtml, documentText, plainDocument, readFragment, validDocument } from '../shared/lesson-document.ts'

test('les listes avec des paragraphes gardent leur numérotation et leurs marques après édition', () => {
  const html = '<h2>Aires</h2><ol><li><p><strong>Carré</strong></p></li><li><p>cm<sup>2</sup></p></li></ol>'
    + '<ul><li><div><u>Tracer</u></div></li><li><em>Comparer</em></li></ul><p>H<sub>2</sub>O &amp; <s>eau</s></p>'
  const doc = lessonDoc(readFragment(html).ops)
  doc.check()
  const ops = lessonOps(doc)
  assert.ok(validDocument(ops))
  assert.equal(documentText(ops), 'Aires\nCarré\ncm2\nTracer\nComparer\nH2O & eau')
  assert.equal(documentHtml(ops), html.replaceAll(/<li><(p|div)>(.*?)<\/\1><\/li>/g, '<li>$2</li>'))
  assert.deepEqual(lessonOps(lessonDoc(ops)), ops)
})

test('la reprise d’un brouillon conserve les espaces, les lignes vides et le texte littéral', () => {
  for (const text of ['', ' ', '\n\n', '   x < 3  \n\n  <b>y</b>\n', 'Énoncé 🧮  ']) {
    const ops = lessonOps(lessonDoc(plainDocument(text)))
    assert.ok(validDocument(ops))
    assert.equal(documentText(ops), text)
    assert.ok(!documentHtml(ops).includes('<b>'))
  }
})

test('les couleurs, surlignages et alignements restent éditables après un aller-retour HTML', () => {
  const { ops } = readFragment('<h2 style="text-align: center">Aire</h2>'
    + '<p align="right"><font color="#369"><strong>A</strong></font> = '
    + '<span style="background-color: rgb(255, 233, 133); color: #235CAD">20 cm<sup>2</sup></span></p>'
    + '<ul><li style="text-align: justify"><p>Tracer.</p></li></ul>')
  const saved = lessonOps(lessonDoc(ops))
  assert.ok(validDocument(saved))
  assert.equal(documentHtml(saved), '<h2 style="text-align: center">Aire</h2>'
  + '<p style="text-align: right"><span style="color: #336699"><strong>A</strong></span> = '
  + '<span style="color: #235cad; background-color: #ffe985">20 cm</span>'
  + '<span style="color: #235cad; background-color: #ffe985"><sup>2</sup></span></p>'
  + '<ul><li style="text-align: justify">Tracer.</li></ul>')
  assert.deepEqual(lessonOps(lessonDoc(readFragment(documentHtml(saved)).ops)), saved)
})

test('le carnet rejette les styles libres et les couleurs invalides', () => {
  for (const value of ['#ffcc11; display:none', '#000" hidden="', 'rgb(256,0,0)', 'url(image)', 'not-a-color']) {
    const ops = [{ insert: 'Texte\n', attributes: { color: value, background: value } }]
    assert.equal(validDocument(ops), false)
    assert.equal(documentHtml(ops), '<p>Texte</p>')
  }
  assert.equal(validDocument([{ insert: '\n', attributes: { align: 'center;display:none' } }]), false)
})

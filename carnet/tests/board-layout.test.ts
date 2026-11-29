import assert from 'node:assert/strict'
import test from 'node:test'
import {
  adjustFrame,
  type BoardWidget,
  drawNext,
  drawRound,
  gridCells,
  placeWidgets,
  validFrame
} from '../shared/board-layout.ts'
import { validateItem } from '../shared/planner.ts'

test('la grille respecte les largeurs et les sauts de ligne, y compris après réduction du nombre de colonnes', () => {
  const widgets: BoardWidget[] = [
    { id: 'c', type: 'instruction', span: 2 },
    { id: 'h', type: 'clock', newRow: true },
    { id: 't', type: 'timer', span: 3 }
  ]
  assert.deepEqual(gridCells(widgets, 3), [
    { row: 0, column: 0, span: 2 }, { row: 1, column: 0, span: 1 }, { row: 2, column: 0, span: 3 }
  ])
  assert.equal(gridCells(widgets, 1)[2]?.span, 1)
  const saved = { x: 12, y: 90, width: 350, height: 190 }
  widgets[1]!.frame = saved
  placeWidgets(widgets, 3)
  assert.equal(widgets[1]!.frame, saved)
  assert.ok(widgets.every(widget => validFrame(widget.frame!)))
})

test('les petits écrans existants restent valides et les poignées ne peuvent pas sortir du tableau', () => {
  const frame = { x: 250, y: 150, width: 320, height: 200 }
  const layout = { columns: 2, widgets: [{ id: 'h', type: 'clock' }] }
  const board = { kind: 'board', title: 'Atelier', layout }
  assert.equal(validateItem(board), undefined)
  assert.deepEqual(adjustFrame(frame, -900, 1000, false), { ...frame, x: 0, y: 800 })
  assert.deepEqual(adjustFrame(frame, 1000, -1000, true), { ...frame, width: 750, height: 120 })
  for (const invalid of [{ frame: { ...frame, y: 900 } }, { frame: null }, { span: 4 }, { newRow: 'oui' }]) {
    assert.ok(validateItem({ ...board, layout: { ...layout, widgets: [{ ...layout.widgets[0], ...invalid }] } }))
  }
})

test('un tirage épuise les entrées distinctes et conserve le tour lorsque la liste change', () => {
  const widget: BoardWidget = { id: 'tirage', type: 'draw', text: ' Ocre\nIndigo\nOCRE\n\nSauge' }
  for (let i = 0; i < 4; i++) widget.drawn = drawNext(widget)
  assert.deepEqual(new Set(widget.drawn), new Set(['Ocre', 'Indigo', 'Sauge']))
  assert.equal(widget.drawn!.length, 3)
  assert.deepEqual(drawRound('ocre\nBleu', widget.drawn), { selected: ['ocre'], remaining: ['Bleu'] })
  const board = { kind: 'board', title: 'Atelier', layout: { columns: 2, background: 'met', widgets: [widget, { id: 'voix', type: 'voice', voice: 'whisper' }] } }
  assert.equal(validateItem(board), undefined)
  assert.ok(validateItem({ ...board, layout: { ...board.layout, widgets: [{ ...widget, drawn: [123] }] } }))
  assert.ok(validateItem({ ...board, layout: { ...board.layout, widgets: [{ id: 'v', type: 'voice', voice: 'unknown' }] } }))
})

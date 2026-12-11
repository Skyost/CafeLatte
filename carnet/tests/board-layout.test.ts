import assert from 'node:assert/strict'
import test from 'node:test'
import { nextLesson } from '../shared/next-lesson.ts'
import {
  adjustFrame,
  alignmentTargets,
  type BoardWidget,
  currentGroups,
  daysUntil,
  drawNext,
  drawRound,
  formGroups,
  gridCells,
  placeWidgets,
  snapFrame,
  stepList,
  validDay,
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

test('les repères rapprochent les bords et les centres dans une tolérance en pixels', () => {
  const start = { x: 100, y: 120, width: 200, height: 240 }
  const area = { width: 1000, height: 500 }
  const targets = alignmentTargets([{ x: 620, y: 700, width: 120, height: 160 }])
  const move = snapFrame(start, 296, 251, false, targets, area)
  assert.deepEqual(move.frame, { ...start, x: 400, y: 380 })
  assert.deepEqual(move.guides, { x: 500, y: 500 })
  const resize = snapFrame(start, 315, 338, true, targets, area)
  assert.deepEqual(resize.frame, { ...start, width: 520, height: 580 })
  assert.deepEqual(resize.guides, { x: 620, y: 700 })
  assert.deepEqual(snapFrame(start, 290, 240, false, targets, area).guides, {})
  assert.ok(validFrame(snapFrame(start, -999, -999, true, targets, area).frame))
})

test('les réglages de surface et de placement restent facultatifs sur les écrans enregistrés', () => {
  const layout = { columns: 1, widgets: [{ id: 'm', type: 'analog', showSeconds: true }], background: 'cleveland' }
  const validate = (extra: object) => validateItem({ kind: 'board', title: 'Temps', layout: { ...layout, ...extra } })
  for (const extra of [{}, { cardOpacity: 40, snap: false, showModuleTitles: false }, { cardOpacity: 100 }, { backgroundFit: 'cover' }, { backgroundFit: 'contain' }]) {
    assert.equal(validate(extra), undefined)
  }
  for (const extra of [{ cardOpacity: 101 }, { cardOpacity: 39 }, { cardOpacity: 80.5 }, { snap: 1 }, { showModuleTitles: 'false' }, { backgroundFit: 'stretch' }]) {
    assert.ok(validate(extra))
  }
})

test('un minuteur accepte les secondes seules et conserve la limite de quatre heures', () => {
  const validate = (minutes: number, seconds: number) => validateItem({
    kind: 'board',
    title: 'Temps',
    layout: { columns: 1, widgets: [{ id: 'm', type: 'timer', minutes, seconds }] }
  })
  assert.equal(validate(0, 1), undefined)
  assert.equal(validate(240, 0), undefined)
  for (const [minutes, seconds] of [[0, 0], [1, 60], [240, 1], [1, -1]] as const) {
    assert.ok(validate(minutes, seconds))
  }
})

test('un tirage épuise les entrées distinctes et conserve le tour lorsque la liste change', () => {
  const widget: BoardWidget = { id: 'tirage', type: 'draw', text: ' Ocre\nIndigo\nOCRE\n\nSauge' }
  for (let i = 0; i < 4; i++) {
    widget.drawn = drawNext(widget)
  }
  assert.deepEqual(new Set(widget.drawn), new Set(['Ocre', 'Indigo', 'Sauge']))
  assert.equal(widget.drawn!.length, 3)
  assert.deepEqual(drawRound('ocre\nBleu', widget.drawn), { selected: ['ocre'], remaining: ['Bleu'] })
  const board = { kind: 'board', title: 'Atelier', layout: { columns: 2, background: 'met', widgets: [widget, { id: 'voix', type: 'voice', voice: 'whisper' }] } }
  assert.equal(validateItem(board), undefined)
  assert.ok(validateItem({ ...board, layout: { ...board.layout, widgets: [{ ...widget, drawn: [123] }] } }))
  assert.ok(validateItem({ ...board, layout: { ...board.layout, widgets: [{ id: 'v', type: 'voice', voice: 'unknown' }] } }))
})

test('les groupes sont équilibrés, suivent la liste et la validation des nouveaux modules', () => {
  const roster = 'Ada\nBen\nCléo\nDan\nEva\nFlo\nGus'
  const byCount = formGroups({ id: 'g', type: 'groups', text: roster, groupBy: 'count', groupValue: 3 })
  assert.deepEqual(byCount.map(group => group.length), [3, 2, 2])
  assert.deepEqual(new Set(byCount.flat()), new Set(roster.split('\n')))
  const bySize = formGroups({ id: 'g', type: 'groups', text: roster, groupBy: 'size', groupValue: 2 })
  assert.deepEqual(bySize.map(group => group.length), [2, 2, 2, 1])
  assert.deepEqual(currentGroups({ id: 'g', type: 'groups', text: 'ada\nBen', groups: [['Ada', 'Cléo'], ['Dan']] }), [['ada']])
  assert.deepEqual(stepList({ id: 's', type: 'steps', text: 'Lire\n\nChercher ', step: 9 }), { steps: ['Lire', 'Chercher'], current: 1 })
  const board = (widget: Partial<BoardWidget>) => ({ kind: 'board', title: 'Atelier', layout: { columns: 2, widgets: [{ id: 'm', type: 'qr', ...widget }] } })
  assert.equal(validateItem(board({ url: 'https://example.org/ressource', text: 'Ressource' })), undefined)
  assert.equal(validateItem(board({ type: 'countdown', date: '2027-02-28' })), undefined)
  for (const invalid of [{ url: 'javascript:alert(1)' }, { type: 'countdown', date: '2027-02-30' }, { type: 'groups', groupValue: 1 }, { type: 'steps', step: -1 }, { type: 'groups', groups: [[1]] }]) {
    assert.ok(validateItem(board(invalid as Partial<BoardWidget>)))
  }
})

test('le compte à rebours compte les jours du calendrier et la séance du jour suit l’horaire', () => {
  const now = new Date(2026, 10, 30, 10, 30)
  assert.ok(validDay('2026-12-25') && !validDay('2026-13-01'))
  assert.equal(daysUntil('2026-12-01', now), 1)
  assert.equal(daysUntil('2026-11-30', now), 0)
  assert.equal(daysUntil('2026-11-20', now), -10)
  const at = (h: number, m = 0) => new Date(2026, 10, 30, h, m).toISOString()
  const lesson = (id: string, start: string, end: string, extra = {}) => ({ id, deleted: false, data: { kind: 'lesson', start, end, ...extra } })
  const items = [
    lesson('fini', at(8), at(9)),
    lesson('annule', at(10), at(11), { sourceStatus: 'cancelled' }),
    lesson('en-cours', at(10), at(11)),
    lesson('ensuite', at(14), at(15)),
    lesson('demain', new Date(2026, 11, 1, 8).toISOString(), new Date(2026, 11, 1, 9).toISOString())
  ]
  assert.equal(nextLesson(items, now)?.item.id, 'en-cours')
  assert.deepEqual(nextLesson(items, new Date(2026, 10, 30, 12)), { item: items[3], current: false })
  assert.equal(nextLesson(items, new Date(2026, 10, 30, 16)), undefined)
})

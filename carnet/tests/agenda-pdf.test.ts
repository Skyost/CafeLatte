import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'
import { register } from 'node:module'
import test from 'node:test'
import type { Content, TDocumentDefinitions } from 'pdfmake/interfaces'

/**
 * Records what the web agenda export prints for shared cases.
 *
 * The mobile app reads the same fixture to check that its own export prints the same text on the
 * same number of sheets. Run with `UPDATE_AGENDA_PDF=1` after an intended change to the web export.
 */
register('./support/vite-imports.ts', import.meta.url)
const { createAgendaPdf } = await import('../app/utils/agenda-pdf.ts')
const recorder = await import('./support/pdfmake-recorder.ts')

interface AgendaCase {
  name: string
  range: 'day' | 'week'
  /** Local date, without time zone, so both platforms read the same wall-clock times. */
  day: string
  filter: string
  items: { id: string, data: Record<string, unknown> }[]
  expected?: { fileName: string, pages: number, texts: string[] }
}

const fixture = new URL('../../packages/shared/fixtures/agenda-pdf.json', import.meta.url)
const cases = JSON.parse(readFileSync(fixture, 'utf8')) as AgendaCase[]

/** List printed strings in reading order, leaving out empty cells. */
function texts(node: Content | undefined): string[] {
  if (node === undefined || node === null) {
    return []
  }
  if (typeof node === 'string' || typeof node === 'number') {
    return String(node) ? [String(node)] : []
  }
  if (Array.isArray(node)) {
    return node.flatMap(child => texts(child as Content))
  }
  const value = node as Record<string, any>
  if ('text' in value) {
    const text = typeof value.text === 'object'
      ? [value.text].flat().map(part => typeof part === 'string' ? part : part.text).join('')
      : String(value.text)
    return text ? [text] : []
  }
  if (value.stack) {
    return texts(value.stack)
  }
  if (value.columns) {
    return texts(value.columns)
  }
  if (value.table) {
    return texts(value.table.body)
  }
  return []
}

/** Print a case with the web export and summarise what ended up on paper. */
async function print(sample: AgendaCase) {
  const file = await createAgendaPdf(sample.range, new Date(sample.day), sample.items as never, sample.filter)
  const document = recorder.selectedDocument()
  const buffer = Buffer.from(await file.arrayBuffer())
  const pages = buffer.toString('latin1').match(/\/Type\s*\/Page\b/g)!.length
  const footer = document.footer as Exclude<TDocumentDefinitions['footer'], Content | undefined>
  return {
    fileName: file.name,
    pages,
    texts: [
      ...texts(document.content),
      ...Array.from({ length: pages }, (_, i) => texts(footer(i + 1, pages, { width: 0, height: 0, orientation: 'portrait' } as never)))
        .flat()
    ]
  }
}

if (process.env.UPDATE_AGENDA_PDF) {
  for (const sample of cases) {
    sample.expected = await print(sample)
  }
  writeFileSync(fixture, JSON.stringify(cases, null, 2) + '\n')
}

for (const sample of cases) {
  test('export PDF de l’agenda : ' + sample.name, async () => {
    assert.ok(sample.expected, 'Lancez le test avec UPDATE_AGENDA_PDF=1 pour enregistrer ce cas.')
    assert.deepEqual(await print(sample), sample.expected)
  })
}

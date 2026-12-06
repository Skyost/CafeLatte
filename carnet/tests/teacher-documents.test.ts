import assert from 'node:assert/strict'
import test from 'node:test'
import { createSessionHandle, teacherCalendarURL, teacherLessonAttachments } from '../server/pronote/pawnote.ts'

function teacherSession(fetcher: Parameters<typeof createSessionHandle>[0]) {
  const session = createSessionHandle(fetcher)
  return Object.assign(session, {
    information: {
      url: 'https://ecole.example/pronote',
      id: 123,
      order: 2,
      accountKind: 8,
      aesKey: 'a'.repeat(16),
      aesIV: 'b'.repeat(16),
      skipCompression: true,
      skipEncryption: true
    },
    instance: {
      version: [2026, 2, 8]
    }
  })
}

test('la lecture des documents utilise le créneau et le cahier du professeur', async () => {
  const link = {
    G: 0,
    N: 'lien',
    L: 'Activité',
    url: 'https://example.org/activite'
  }
  const file = { G: 1, N: 'document', L: 'Cours.pdf' }
  const session = teacherSession(async (request) => {
    const payload = JSON.parse(String(request.content))
    assert.equal(payload.id, 'PageSaisieCahierDeTextes')
    assert.deepEqual(payload.dataSec.data.cours, { N: 'cours', G: 3 })
    assert.equal(payload.dataSec.data.numeroSemaine, 12)
    assert.equal(payload.dataSec.Signature.onglet, 28)
    const journal = {
      cours: {
        V: {
          N: 'cours'
        }
      },
      listeContenus: {
        V: [{
          ListePieceJointe: {
            V: [link]
          }
        }]
      },
      ListeTravailAFaire: {
        V: [{
          cours: {
            V: {
              N: 'cours'
            }
          },
          ListePieceJointe: {
            V: [file]
          }
        }, {
          cours: {
            V: {
              N: 'autre'
            }
          },
          ListePieceJointe: {
            V: [link]
          }
        }]
      }
    }
    return {
      status: 200,
      headers: new Headers(),
      content: JSON.stringify({
        dataSec: {
          data: {
            listeCahiersDeTexte: {
              V: [journal]
            }
          }
        }
      })
    }
  })
  const [activity, pdf, other] = await teacherLessonAttachments(session, { id: 'cours', kind: 3 }, 12)
  assert.equal(other, undefined)
  assert.equal(activity?.url, link.url)
  assert.equal(pdf?.name, file.L)
  assert.ok(pdf?.url.startsWith('https://ecole.example/pronote/FichiersExternes/'))
})

test('le lien iCal utilise les deux paramètres du compte professeur', async () => {
  let parameters: string | undefined = 'paramètre & propre'
  const session = teacherSession(async (request) => {
    const wire = JSON.parse(String(request.content))
    assert.equal(wire.id, 'PageInfosPerso')
    assert.deepEqual(wire.dataSec, {
      Signature: {
        onglet: 49
      }
    })
    const account = {
      iCal: {
        liste: {
          V: [{ paramICal: 'jeton', paramSuppl: parameters }]
        }
      }
    }
    return {
      status: 200,
      headers: new Headers(),
      content: JSON.stringify({
        dataSec: {
          data: account
        }
      })
    }
  })
  const url = await teacherCalendarURL(session)
  assert.equal(url?.pathname, '/pronote/ical/mesinformations.ics')
  assert.equal(url?.searchParams.get('icalsecurise'), 'jeton')
  assert.equal(url?.searchParams.get('param'), parameters)
  parameters = undefined
  assert.equal(await teacherCalendarURL(session), null)
})

test('la bibliothèque ne modifie que la ressource choisie et vérifie le résultat chez le professeur', async () => {
  const { editLibraryResource, validLibraryEdit } = await import('../server/pronote/document-library.ts')
  const { saveTeacherLibraryResource } = await import('../server/pronote/pawnote.ts')
  const { updateDraftReferences } = await import('../shared/document-library.ts')
  const file = { libraryId: 'target', label: 'Triangles.pdf', providerName: 'Triangles.pdf' }
  const link = { libraryId: 'link', url: 'https://exemple.fr/lecon', label: 'Leçon' }
  const first = { writable: true, rows: [
    { N: 'target', L: file.label, G: 1 }, { N: 'other', L: file.label, G: 1 }, { N: 'link', G: 0, url: link.url, L: link.label }
  ] }
  const fail = (_status: number, message: string): never => {
    throw Error(message)
  }
  const rename = { operation: 'rename' as const, file, name: 'Figures.pdf' }
  assert.ok(validLibraryEdit(rename))
  assert.equal(validLibraryEdit({ ...rename, name: 'Figures.exe' }), false)
  assert.equal(validLibraryEdit({ operation: 'bogus', file }), false)
  const renamed = { ...first, rows: first.rows.map(r => r.N === 'target' ? { ...r, L: rename.name } : r) }
  const edited = await editLibraryResource(first, rename, async () => renamed, async (row, confirmed) => {
    assert.equal(confirmed, false)
    assert.deepEqual(row, { N: 'target', E: 2, G: 1, L: 'Figures.pdf' })
    return { listeFichiersSuppressionAConfirmer: { V: [] } }
  }, fail)
  assert.equal(edited.page, renamed)
  const stale = () => assert.fail('aucune écriture')
  await assert.rejects(editLibraryResource(renamed, rename, stale, stale, fail), /changé/)
  await assert.rejects(editLibraryResource({ ...first, rows: [...first.rows, { N: 'target', G: 4, L: '' }] }, rename, stale, stale, fail), /changé/)
  await assert.rejects(editLibraryResource({ ...first, writable: false }, rename, stale, stale, fail), /permet pas/)
  await assert.rejects(editLibraryResource(first, { ...rename, name: 'Leçon' }, stale, stale, fail), /existe déjà/)
  await assert.rejects(editLibraryResource(first, rename, async () => first, async () => ({}), fail), /confirmé/)
  const references = [{ ...file }, { ...file, libraryId: 'other' }]
  updateDraftReferences(references, rename, [])
  assert.deepEqual(references.map(f => f.label), [rename.name, file.label])
  const removed = { ...first, rows: first.rows.filter(r => r.N !== link.libraryId) }
  const warning = 'Ce lien est utilisé dans plusieurs cahiers.'
  const report = { listeFichiersSuppressionAConfirmer: { V: [{ N: 'link', G: 0 }] }, _messagesErreur_: [warning] }
  const prompts: boolean[] = []
  const session = teacherSession(async (request) => {
    const wire = JSON.parse(String(request.content))
    assert.equal(wire.id, 'SaisieCahierDeTextes')
    const data = wire.dataSec.data
    prompts.push(data.forcerSaisie)
    assert.equal(data.ListeCahierDeTextes, undefined)
    assert.deepEqual(data.ListeFichiers, [{ N: 'link', G: 0, E: 3, L: link.label, url: link.url }])
    return { status: 200, headers: new Headers(), content: JSON.stringify({ dataSec: { RapportSaisie: data.forcerSaisie ? {} : report } }) }
  })
  const save = (row: Record<string, unknown>, confirmed: boolean) => saveTeacherLibraryResource(session, { id: 'course' }, 12, row, confirmed)
  const deletion = { operation: 'delete' as const, file: link }
  assert.equal((await editLibraryResource(first, deletion, stale, save, fail)).confirmation, warning)
  assert.equal((await editLibraryResource(first, { ...deletion, confirmation: 'autre message' }, stale, save, fail)).confirmation, warning)
  assert.equal((await editLibraryResource(first, { ...deletion, confirmation: warning }, async () => removed, save, fail)).page, removed)
  assert.deepEqual(prompts, [false, false, false, true])
  await assert.rejects(editLibraryResource(first, deletion, stale, async () => ({ ...report, listeFichiersSuppressionAConfirmer: { V: [{ N: 'other' }] } }), fail), /vérifier/)
})

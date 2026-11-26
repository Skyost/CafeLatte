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

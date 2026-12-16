// Isolate the integration tests from all external provider accounts.
import { readFile } from 'node:fs/promises'

// Exercise the installed SDK against a local teacher portal. A new token immediately
// invalidates the previous one, even when the subsequent profile request fails.
let generation = 0
let device: string
let accepted = false
function teacherPortal(url: URL, body: unknown) {
  if (url.pathname.endsWith('/mobile.professeur.html')) {
    return new Response('<title>PRONOTE 2026.2.9</title><script>Start({h:123,a:8})</script>')
  }
  const { id, dataSec } = JSON.parse(String(body))
  const reply = (data: object) => Response.json({ dataSec: { data } })
  const date = { V: '31/08/2026' }
  switch (id) {
    case 'FonctionParametres':
      return reply({
        identifiantNav: 'browser',
        General: {
          versionPN: '2026.2.9', JourOuvre: date, PremierLundi: date, PremiereDate: date, DerniereDate: date,
          ListeHeuresFin: { V: [] }, ListePeriodes: [], listeJoursFeries: { V: [] }, PlacesParJour: 10,
          DomainesFrequences: { 1: { V: '[]' }, 2: { V: '[]' } }, LibellesFrequences: {}
        }
      })
    case 'Identification': {
      const input = dataSec.data
      if (!generation) {
        device = input.uuidAppliMobile
      }
      accepted = input.identifiant === 'prof' && device === input.uuidAppliMobile
        && (input.loginTokenSAV === '' || input.loginTokenSAV === 'device-' + generation)
      return reply({ login: input.identifiant, challenge: 'fixture' })
    }
    case 'Authentification': {
      if (!accepted) {
        return reply({ Acces: 1 })
      }
      generation++
      const prompt = generation === 3
        ? {
            actionsDoubleAuth: { V: '[3]' }, modesPossibles: { V: '[1]' },
            reglesSaisieMDP: { min: 8, max: 32, regles: { V: '[]' } }
          }
        : {}
      return reply({ cle: '', jetonConnexionAppliMobile: 'device-' + generation, ...prompt })
    }
    case 'SecurisationCompteDoubleAuth':
      return reply({ result: true, dejaConnu: false, jetonConnexionAppliMobile: 'device-' + generation })
    case 'ParametresUtilisateur':
      if (generation === 2) {
        return new Response(null, { status: 503 })
      }
      return reply({
        ressource: { N: 'teacher', G: 3, L: 'Professeur', Etablissement: { V: { L: 'Collège' } } },
        autorisations: {}, listeOnglets: []
      })
    case 'PageInfosPerso':
      return reply({})
    case 'PageEmploiDuTemps':
      // Force expiration of the session cached after the interactive sign-in.
      if (generation === 1) {
        return new Response(null, { status: 503 })
      }
      return reply({ ListeCours: [] })
    default:
      throw new Error('Unexpected teacher request')
  }
}

const originalFetch = globalThis.fetch
globalThis.fetch = async (input, options) => {
  const url = new URL(input instanceof Request ? input.url : input)
  if (url.hostname === '127.0.0.1') {
    return originalFetch(input, options)
  }
  if (url.hostname === 'school.example.invalid') {
    if (url.pathname.startsWith('/device/')) {
      return teacherPortal(url, options?.body)
    }
    if (url.pathname === '/missing.ics') {
      return new Response('BEGIN:VCALENDAR\r\nVERSION:2.0\r\nEND:VCALENDAR')
    }
    const date = new Date()
    date.setUTCHours(9, 0, 0, 0)
    const instant = date.toISOString().replaceAll('-', '').replaceAll(':', '').split('.')[0] + 'Z'
    return new Response(
      [
        'BEGIN:VCALENDAR',
        'VERSION:2.0',
        'BEGIN:VEVENT',
        'UID:test-course',
        'DTSTART:' + instant,
        'SUMMARY:Fractions',
        'END:VEVENT',
        'END:VCALENDAR'
      ].join('\r\n')
    )
  }
  if (url.hostname === 'api.revenuecat.com') {
    const id = url.pathname.match(/^\/v2\/projects\/proj_fixture\/customers\/([a-f0-9-]{36})\/subscriptions$/)?.[1]
    if (!id || url.searchParams.get('environment') !== 'production' || options?.redirect !== 'manual'
      || new Headers(options?.headers).get('Authorization') !== 'Bearer sk_fixture') {
      throw new Error('Unexpected RevenueCat request')
    }
    const state = (await readFile(process.env.MOCK_STATUS!, 'utf8')).trim()
    if (state === 'offline') {
      return new Response(null, { status: 503 })
    }
    if (state === 'redirect') {
      return Response.redirect('https://example.invalid', 302)
    }
    return Response.json({
      items: state === 'inactive'
        ? []
        : [{
            environment: state === 'sandbox' ? 'sandbox' : 'production',
            gives_access: state !== 'expired',
            entitlements: { items: [{ lookup_key: state === 'other' ? 'other' : 'carnet' }] },
            management_url: 'https://billing.example.invalid/manage'
          }],
      next_page: null
    })
  }
  throw new Error('Unexpected outgoing request in isolated provider test: ' + url.origin + url.pathname)
}

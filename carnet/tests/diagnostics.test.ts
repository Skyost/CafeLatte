import assert from 'node:assert/strict'
import test from 'node:test'
import { defineCafeLatteConfig } from '../server/config.ts'
import { diagnosticEvent } from '../shared/diagnostics.ts'

test('le DSN est facultatif et une valeur vide explicite prime sur les bindings', (t) => {
  const env = {
    CAFELATTE_SENTRY_DSN: 'https://public@errors.example/42'
  }
  assert.equal(defineCafeLatteConfig({})({}).sentryDsn, '')
  assert.equal(defineCafeLatteConfig({})(env).sentryDsn, env.CAFELATTE_SENTRY_DSN)
  assert.equal(defineCafeLatteConfig({ sentryDsn: '' })(env).sentryDsn, '')
  const warning = t.mock.method(console, 'warn', () => {})
  const invalid = defineCafeLatteConfig({
    sentryDsn: 'https://public:secret@errors.example/42'
  })({})
  assert.equal(invalid.sentryDsn, '')
  assert.equal(warning.mock.callCount(), 1)
  assert.doesNotMatch(String(warning.mock.calls[0]?.arguments), /secret/)
})

test('les rapports conservent la ligne de code et excluent le contenu privé', () => {
  const secret = 'private-fixture'
  const event = diagnosticEvent({
    type: undefined,
    message: secret,
    breadcrumbs: [{ message: secret }],
    request: { url: secret },
    extra: { lesson: secret },
    user: { email: secret },
    exception: {
      values: [{
        type: 'TypeError',
        value: secret,
        stacktrace: {
          frames: [{
            filename: '/home/' + secret + '/agenda.js?user=' + secret,
            function: 'save',
            lineno: 14,
            vars: { token: secret },
            context_line: secret
          }]
        }
      }]
    }
  }, 'navigateur')
  assert.ok(event)
  assert.ok(!JSON.stringify(event).includes(secret))
  assert.equal(event.exception?.values?.[0]?.stacktrace?.frames?.[0]?.lineno, 14)
  assert.equal(diagnosticEvent({ type: undefined, message: secret }, 'serveur'), null)
})

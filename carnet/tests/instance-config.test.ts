import assert from 'node:assert/strict'
import test from 'node:test'
import { defineCafeLatteConfig } from '../server/config.ts'

test('la liste d’accès utilise les adresses exactes et respecte la priorité de la configuration', () => {
  const load = defineCafeLatteConfig({})
  const env = {
    CAFELATTE_ALLOWED_EMAILS: ' Prof@Exemple.fr , prof@exemple.fr, prof+college@exemple.fr'
  }
  assert.deepEqual(load({}).access.allowedEmails, [])
  assert.deepEqual(load({ CAFELATTE_ALLOWED_EMAILS: '' }).access.allowedEmails, [])
  assert.deepEqual(load(env).access.allowedEmails, ['prof@exemple.fr', 'prof+college@exemple.fr'])
  assert.deepEqual(defineCafeLatteConfig({
    access: {
      allowedEmails: [' Autre@exemple.fr ']
    }
  })(env).access.allowedEmails, ['autre@exemple.fr'])
  assert.deepEqual(defineCafeLatteConfig({
    access: {
      allowedEmails: []
    }
  })(env).access.allowedEmails, [])
  for (const value of [42, {}, ',', 'exemple.fr', '*@exemple.fr', 'prof@exemple.fr,erreur']) {
    assert.throws(() => load({ CAFELATTE_ALLOWED_EMAILS: value }), /CAFELATTE_ALLOWED_EMAILS/)
  }
})

test('les dispenses de paiement sont privées à une instance et indépendantes des autorisations de connexion', () => {
  const env = {
    CAFELATTE_BILLING_EXEMPT_EMAILS: ' Prof@Exemple.fr,prof@exemple.fr ',
    CAFELATTE_ALLOWED_EMAILS: 'collegue@exemple.fr',
    CAFELATTE_BILLING_MODE: 'revenuecat'
  }
  const load = defineCafeLatteConfig({})
  assert.deepEqual(load({}).billing.exemptEmails, [])
  assert.deepEqual(load(env).billing.exemptEmails, ['prof@exemple.fr'])
  assert.deepEqual(load(env).access.allowedEmails, ['collegue@exemple.fr'])
  const invalid = { ...env, CAFELATTE_BILLING_EXEMPT_EMAILS: '*@exemple.fr' }
  assert.throws(() => load(invalid), /CAFELATTE_BILLING_EXEMPT_EMAILS/)
  const override = defineCafeLatteConfig({
    billing: {
      exemptEmails: [' Direction@exemple.fr ']
    }
  })(invalid)
  assert.deepEqual(override.billing.exemptEmails, ['direction@exemple.fr'])
  assert.equal(override.billing.mode, 'revenuecat')
  assert.deepEqual(defineCafeLatteConfig({
    billing: {
      exemptEmails: []
    }
  })(env).billing.exemptEmails, [])
})

test('une instance peut adapter une durée et son hébergeur en conservant les autres valeurs', () => {
  const defaults = defineCafeLatteConfig({})({})
  assert.equal(defaults.durations.rememberedWebSessionDays, 30)
  const config = defineCafeLatteConfig({
    durations: {
      loginCodeMinutes: 3
    },
    hosting: {
      node: 'Mon collège'
    },
    cleanupCron: '15 * * * *'
  })({})
  assert.deepEqual(config.durations, { ...defaults.durations, loginCodeMinutes: 3 })
  assert.deepEqual(config.hosting, { ...defaults.hosting, node: 'Mon collège' })
  assert.equal(config.cleanupCron, '15 * * * *')
  assert.deepEqual(defineCafeLatteConfig({})({}), defaults)
})

test('une durée invalide est signalée à la lecture de la configuration', () => {
  for (const value of [0, -1, 0.5, Infinity, Number.MAX_SAFE_INTEGER]) {
    assert.throws(() => defineCafeLatteConfig({
      durations: {
        unusedFileHours: value
      }
    })({}), /unusedFileHours/)
  }
})

test('chaque champ configuré prime sur son environnement, y compris avec des bindings Worker', () => {
  const load = defineCafeLatteConfig({
    url: 'https://local.example',
    email: {
      driver: 'smtp'
    }
  })
  const env = {
    CAFELATTE_SECRET: 'runtime-only',
    CAFELATTE_PUBLIC_ORIGIN: 'https://ignored.example',
    CAFELATTE_MAIL_DRIVER: 'invalid',
    CAFELATTE_MAIL_FROM: 'from@example.org',
    CAFELATTE_WEB_SESSION_HOURS: '6',
    DATABASE: {}
  }
  const config = load(env)
  assert.equal(config.url, 'https://local.example')
  assert.equal(config.secret, env.CAFELATTE_SECRET)
  assert.equal(config.email.driver, 'smtp')
  assert.equal(config.email.from, env.CAFELATTE_MAIL_FROM)
  assert.equal(config.durations.webSessionHours, 6)
  assert.equal(load({}).secret, '')
  assert.throws(() => defineCafeLatteConfig({})(env), /CAFELATTE_MAIL_DRIVER/)
})

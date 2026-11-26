import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import test from 'node:test'
import { fileURLToPath } from 'node:url'
import { defineCafeLatteConfig } from '../server/config.ts'
import { createCodeMailer } from '../server/email/mailer.ts'
import { renderLoginCode } from '../server/email/message.ts'

const code = { to: 'teacher@example.invalid', code: '001234', minutes: 3 }
const from = 'carnet@example.invalid'

test('le code reste copiable en un seul bloc et la durée configurée figure dans les deux versions', () => {
  for (const [minutes, duration] of [[1, '1 minute'], [3, '3 minutes']] as const) {
    const message = renderLoginCode({ ...code, minutes })
    for (const body of [message.text, message.html!]) {
      assert.ok(body.includes(duration))
      assert.ok(body.includes('Usage unique'))
      assert.equal(body.split(code.code).length, 2)
    }
    assert.ok(message.text.split('\n\n').includes(code.code))
    assert.ok(message.html!.includes('>' + code.code + '</p>'))
  }
})

test('le fichier de langue SimpleMailer reprend le modèle du carnet avec les paramètres du relais', () => {
  const script = fileURLToPath(new URL('../scripts/export-mail-template.ts', import.meta.url))
  const locale = JSON.parse(execFileSync(process.execPath, [script], { encoding: 'utf8' }))
  const expected = renderLoginCode(code)
  assert.equal(locale.subject, expected.subject)
  for (const [template, rendered] of [[locale.html, expected.html!], [locale.txt, expected.text]]) {
    assert.equal(template.replace('{{ code }}', code.code).replace('{{ minutes }} min', '3 minutes'), rendered)
  }
})

test('la disponibilité et la sélection du transport suivent les réglages effectifs', async () => {
  const config = defineCafeLatteConfig({
    email: {
      from
    }
  })({})
  let received: unknown
  const binding = {
    async send(value: unknown) {
      received = value
    }
  }
  assert.equal(createCodeMailer(config, undefined), undefined)
  assert.ok(createCodeMailer(config, undefined, undefined, true))
  const mailer = createCodeMailer(config, undefined, binding)!
  assert.equal(mailer.provider, 'Cloudflare Email Service')
  await mailer.send(code)
  assert.deepEqual(received, { ...config.email.render(code), from, to: code.to })
  config.email.resendApiKey = 'fixture'
  assert.equal(createCodeMailer(config, undefined, binding)?.provider, 'Resend')
  config.email.driver = 'smtp'
  assert.equal(createCodeMailer(config, undefined, binding), undefined)
  config.email.driver = 'dev-console'
  assert.equal(createCodeMailer(config, undefined, binding), undefined)
  assert.ok(createCodeMailer(config, undefined, undefined, true))
})

test('SimpleMailer utilise le Worker lié pour les appels dans la même zone', async (t) => {
  const config = defineCafeLatteConfig({})({
    CAFELATTE_MAIL_DRIVER: 'simplemailer-template',
    CAFELATTE_SIMPLEMAILER_URL: 'https://site.example.invalid/',
    CAFELATTE_SIMPLEMAILER_API_KEY: 'fixture'
  })
  const publicFetch = t.mock.method(globalThis, 'fetch', () => {
    throw new Error('Unexpected public fetch')
  })
  const relay = {
    fetch: t.mock.fn<typeof fetch>(async (url, options) => {
      assert.equal(url, 'https://site.example.invalid/send.php')
      assert.equal(new Headers(options?.headers).get('X-Api-Key'), 'fixture')
      return Response.json({ ok: true })
    })
  }
  await createCodeMailer(config, undefined, undefined, false, relay)!.send(code)
  assert.equal(relay.fetch.mock.callCount(), 1)
  assert.equal(publicFetch.mock.callCount(), 0)
})

for (const driver of ['simplemailer-free', 'simplemailer-template', 'resend'] as const) {
  test('requête et échec de livraison avec ' + driver, async (t) => {
    const config = defineCafeLatteConfig({
      email: {
        driver,
        from: driver === 'resend' ? from : '',
        resendApiKey: 'fixture',
        simpleMailerApiKey: 'fixture',
        simpleMailerUrl: 'https://relay.example.invalid/mail/',
        render: ({ code }) => ({ subject: 'Code', text: code, html: '<b>' + code + '</b>' }),
        templateParams: ({ code, minutes }) => ({ otp: code, duration: minutes })
      }
    })({})
    const mailer = createCodeMailer(config, undefined)!
    const send = t.mock.method(globalThis, 'fetch', async (url, options) => {
      assert.equal(options.redirect, 'manual')
      assert.equal(url, driver === 'resend' ? 'https://api.resend.com/emails' : 'https://relay.example.invalid/mail/send.php')
      const headers = new Headers(options.headers)
      assert.equal(driver === 'resend' ? headers.get('Authorization') : headers.get('X-Api-Key'),
        driver === 'resend' ? 'Bearer fixture' : 'fixture')
      const rendered = config.email.render(code)
      assert.deepEqual(JSON.parse(options.body), driver === 'simplemailer-template'
        ? {
            to: code.to,
            locale: 'fr',
            params: {
              otp: code.code,
              duration: code.minutes
            }
          }
        : driver === 'resend' ? { from, to: [code.to], ...rendered } : { to: code.to, ...rendered })
      return Response.json({ ok: true })
    })
    await mailer.send(code)
    send.mock.mockImplementation(async () => Response.redirect('https://other.example.invalid', 307))
    await assert.rejects(mailer.send(code))
    send.mock.mockImplementation(async () => new Response(null, { status: 503 }))
    await assert.rejects(mailer.send(code))
    if (driver !== 'resend') {
      send.mock.mockImplementation(async () => Response.json({ error: 'mail_failed' }))
      await assert.rejects(mailer.send(code))
    }
  })
}

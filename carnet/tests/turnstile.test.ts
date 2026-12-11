import assert from 'node:assert/strict'
import test from 'node:test'
import { checkLoginChallenge } from '../server/security/turnstile.ts'

const keys = { siteKey: 'public', secretKey: 'private' }
const host = 'carnet.example.org'

test('la demande de code exige une preuve avant le comptage et reste facultative en auto-hébergement', async () => {
  const unexpected = () => assert.fail('Le service externe ne doit pas être appelé.')
  assert.equal(await checkLoginChallenge({ siteKey: '', secretKey: '' }, undefined, host, unexpected), undefined)
  for (const token of [null, {}, '', ' ', 'x'.repeat(2049)]) {
    assert.equal((await checkLoginChallenge(keys, token, host, unexpected))?.status, 428)
  }
  for (const partial of [{ ...keys, siteKey: '' }, { ...keys, secretKey: '' }]) {
    assert.equal((await checkLoginChallenge(partial, 'token', host, unexpected))?.status, 503)
  }
})

test('la preuve doit être validée par Cloudflare pour le bon domaine et la bonne action', async () => {
  const ok = { success: true, hostname: host, action: 'login_code' }
  const verify = (response: Response) => checkLoginChallenge(keys, 'token', host, async (url, init) => {
    assert.equal(url, 'https://challenges.cloudflare.com/turnstile/v0/siteverify')
    assert.equal(init?.method, 'POST')
    assert.deepEqual(Object.fromEntries(init?.body as URLSearchParams), { secret: keys.secretKey, response: 'token' })
    return response
  })
  assert.equal(await verify(Response.json(ok)), undefined)
  for (const result of [{ ...ok, hostname: 'other.example.org' }, { ...ok, action: 'other' }, { 'success': false, 'error-codes': ['timeout-or-duplicate'] }]) {
    assert.equal((await verify(Response.json(result)))?.status, 403)
  }
  for (const response of [Response.json({ 'error-codes': ['invalid-input-secret'] }), new Response(null, { status: 503 }), new Response('invalid')]) {
    assert.equal((await verify(response))?.status, 503)
  }
  assert.equal((await checkLoginChallenge(keys, 'token', host, () => Promise.reject(new Error('offline'))))?.status, 503)
})

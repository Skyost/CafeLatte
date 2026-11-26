import assert from 'node:assert/strict'
import test from 'node:test'
import { ApiError, readApiResponse } from '../app/utils/api-response.ts'

test('le carnet traduit les pertes de connexion et préserve les erreurs métier', async () => {
  for (const request of [
    () => Promise.reject(new TypeError('Failed to fetch')),
    () => Promise.resolve(new Response('<html>Bad Gateway</html>', { status: 502 })),
    () => Promise.resolve(new Response(new ReadableStream({
      start(controller) { controller.error(new TypeError('Load failed')) }
    })))
  ]) {
    await assert.rejects(() => readApiResponse(request(), false),
      e => e instanceof ApiError && e.code === 'connection' && /injoignable|hors ligne/.test(e.message))
  }
  await assert.rejects(() => readApiResponse(Promise.resolve(new Response('not JSON')), false), /illisible/)
  const body = JSON.stringify({ data: { code: 'teacher_login_required', message: 'Reliez votre compte.', portal: 'college' } })
  await assert.rejects(() => readApiResponse(Promise.resolve(new Response(body, { status: 409 })), false),
    e => e instanceof ApiError && e.portal === 'college' && e.message === 'Reliez votre compte.')
})

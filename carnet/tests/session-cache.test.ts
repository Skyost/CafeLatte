import test from 'node:test'
import assert from 'node:assert/strict'
import { createSessionCache } from '../server/utils/session-cache.ts'

function setup() {
  let time = 0
  const opened: string[] = []
  const cache = createSessionCache<string>({
    idle: 100,
    lifetime: 1000,
    limit: 2,
    now: () => time
  })
  const open = (name: string, version: string | undefined = 'v1') => async () => {
    opened.push(name)
    return { session: name, version }
  }
  return {
    cache,
    opened,
    open,
    advance: (ms: number) => (time += ms)
  }
}

test('une session reconnectée est réutilisée tant qu’elle sert', async () => {
  const { cache, opened, open, advance } = setup()
  assert.equal(await cache.use('prof', 'v1', open('a'), async s => s), 'a')
  advance(90)
  assert.equal(await cache.use('prof', 'v1', open('b'), async s => s), 'a')
  advance(90)
  // Each successful use extends the idle delay.
  assert.equal(await cache.use('prof', 'v1', open('c'), async s => s), 'a')
  assert.deepEqual(opened, ['a'])
})

test('une session inactive, trop ancienne ou d’autres identifiants impose une reconnexion', async () => {
  const { cache, opened, open, advance } = setup()
  await cache.use('prof', 'v1', open('a'), async s => s)
  advance(150)
  assert.equal(await cache.use('prof', 'v1', open('b'), async s => s), 'b')
  assert.equal(await cache.use('prof', 'v2', open('c', 'v2'), async s => s), 'c')
  for (let i = 0; i < 12; i++) {
    advance(90)
    await cache.use('prof', 'v2', open('d', 'v2'), async s => s)
  }
  assert.deepEqual(opened, ['a', 'b', 'c', 'd'])
})

test('les appels sur une même session passent l’un après l’autre', async () => {
  const { cache, open } = setup()
  await cache.use('prof', 'v1', open('a'), async s => s)
  const order: string[] = []
  let release!: () => void
  const first = cache.use('prof', 'v1', open('x'), async () => {
    order.push('début 1')
    await new Promise<void>(resolve => (release = resolve))
    order.push('fin 1')
  })
  const second = cache.use('prof', 'v1', open('y'), async () => {
    order.push('début 2')
  })
  await new Promise(resolve => setTimeout(resolve, 5))
  release()
  await Promise.all([first, second])
  assert.deepEqual(order, ['début 1', 'fin 1', 'début 2'])
})

test('une session expirée côté fournisseur est remplacée une fois, une erreur de requête la conserve', async () => {
  const { cache, opened, open } = setup()
  await cache.use('prof', 'v1', open('a'), async s => s)
  const expired = await cache.use('prof', 'v1', open('b'), async (s) => {
    if (s === 'a') {
      throw new Error('SessionExpired')
    }
    return s
  })
  assert.equal(expired, 'b')
  const notFound = Object.assign(new Error('Créneau introuvable'), { statusCode: 409 })
  await assert.rejects(cache.use('prof', 'v1', open('c'), async () => {
    throw notFound
  }), notFound)
  assert.equal(await cache.use('prof', 'v1', open('d'), async s => s), 'b')
  assert.deepEqual(opened, ['a', 'b'])
  // A failure on a brand new session is reported without another sign-in.
  await assert.rejects(cache.use('autre', 'v1', open('e'), async () => {
    throw new Error('PRONOTE')
  }), /PRONOTE/)
  assert.deepEqual(opened, ['a', 'b', 'e'])
})

test('une session sans version n’est pas conservée et le cache reste borné', async () => {
  const { cache, opened, open } = setup()
  await cache.use('prof', null, open('a', undefined), async s => s)
  await cache.use('prof', null, open('b', undefined), async s => s)
  assert.deepEqual(opened, ['a', 'b'])
  for (const key of ['1', '2', '3']) {
    await cache.use(key, 'v1', open(key), async s => s)
  }
  assert.equal(cache.size, 2)
})

test('les premières lectures simultanées partagent une seule connexion et sa file', async () => {
  const { cache, open, opened } = setup()
  const order: string[] = []
  const read = (name: string) => cache.use('prof', 'v1', open(name, 'v2'), async (session) => {
    order.push('début ' + name)
    await Promise.resolve()
    order.push('fin ' + name)
    return session
  })
  assert.deepEqual(await Promise.all([read('a'), read('b')]), ['a', 'a'])
  assert.deepEqual(order, ['début a', 'fin a', 'début b', 'fin b'])
  assert.equal(await cache.use('prof', 'v2', open('c'), async s => s), 'a')
  assert.deepEqual(opened, ['a'])
})

test('une limitation PRONOTE suspend les tentatives du compte puis permet la relecture', async () => {
  const { cache, open, opened, advance } = setup()
  const limited = Object.assign(new Error('PRONOTE'), { statusCode: 429 })
  const read = (key: string) => cache.use(key, 'v1', open(key), async s => s)
  await assert.rejects(cache.use('prof', 'v1', async () => {
    throw limited
  }, async s => s), limited)
  await assert.rejects(read('prof'), limited)
  assert.equal(await read('autre'), 'autre')
  advance(4 * 60_000)
  await assert.rejects(read('prof'), limited)
  advance(60_000)
  assert.equal(await read('prof'), 'prof')
  await assert.rejects(cache.use('prof', 'v1', open('bis'), async () => {
    throw limited
  }), limited)
  await assert.rejects(read('prof'), limited)
  assert.deepEqual(opened, ['autre', 'prof'])
})

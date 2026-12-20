import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { DatabaseSync } from 'node:sqlite'
import test from 'node:test'
import { parseEnv } from 'node:util'
import { archive, forge, packageName, projectId, serviceUnit, setup, type System } from '../setup.mts'
import { revisions } from '../server/database/schema.ts'

test('la commande d’installation peut lire le script sur l’entrée standard de Node', () => {
  const output = execFileSync(process.execPath, ['--input-type=module-typescript', '-', '--help'], {
    input: readFileSync(new URL('../setup.mts', import.meta.url)), encoding: 'utf8'
  })
  assert.match(output, /node setup\.mts .*--upgrade/)
})

test('l’installation refuse une adresse ou une version invalide avant le téléchargement', async (t) => {
  const request = t.mock.method(globalThis, 'fetch', () => assert.fail('requête imprévue'))
  for (const address of ['http://example.org', 'https://user@example.org', 'https://example.org/app', 'https://example.org?x=1']) {
    await assert.rejects(setup([address]), /node setup/)
  }
  await assert.rejects(setup(['--version', '2.0.0-beta.1', '--upgrade']), /node setup/)
  assert.equal(request.mock.callCount(), 0)
})

test('la recherche d’une version précise ne masque ni une panne de La Forge ni un mauvais numéro', async (t) => {
  const endpoint = `${forge}/api/v4/projects/${projectId}/releases/v1.2.3`
  const responses = [
    new Response(null, { status: 503 }),
    Response.json({ tag_name: 'v1.2.4' }),
    Response.json({ tag_name: 'v1.2.3', upcoming_release: true })
  ]
  t.mock.method(globalThis, 'fetch', async (url: string) => {
    assert.equal(url, endpoint)
    return responses.shift()
  })
  const install = () => setup(['https://carnet.example.org', '--version', '1.2.3'])
  await assert.rejects(install, /HTTP 503/)
  await assert.rejects(install, /Aucune version stable/)
  await assert.rejects(install, /Aucune version stable/)
})

test('la mise à jour d’un tag carnet-v vers un tag commun vérifie l’archive et préserve les données', async (t) => {
  const root = mkdtempSync(join(tmpdir(), 'cafe-latte-setup-'))
  t.after(() => rmSync(root, { recursive: true, force: true }))
  const target = join(root, 'carnet')
  const bundle = join(root, 'archive')
  for (const name of ['server', 'public', 'database']) {
    mkdirSync(join(bundle, name), { recursive: true })
  }
  for (const name of ['server/index.mjs', 'public/carnet-offline.js']) {
    writeFileSync(join(bundle, name), '')
  }
  copyFileSync(new URL('../.env.example', import.meta.url), join(bundle, '.env.example'))
  copyFileSync(new URL('../server/database/sqlite.ts', import.meta.url), join(bundle, 'database/sqlite.ts'))
  const pack = (version: string, schema: readonly unknown[]) => {
    writeFileSync(join(bundle, 'database/schema.ts'), 'export const revisions = ' + JSON.stringify(schema))
    writeFileSync(join(bundle, 'server/VERSION'), version)
    return execFileSync('tar', ['-czf', '-', '-C', bundle, 'server', 'public', 'database', '.env.example'])
  }

  let version = '0.3.0'
  let bytes = pack(version, revisions.slice(0, -1))
  let damaged = false
  let wrongRegistry = false
  let downloads = 0
  const project = forge + '/api/v4/projects/' + projectId
  t.mock.method(globalThis, 'fetch', async (url: string) => {
    const file = `${project}/packages/generic/${packageName}/${version}/${archive}`
    const release = {
      tag_name: (version === '0.3.0' ? 'carnet-v' : 'v') + version,
      description: createHash('sha256').update(bytes).digest('hex') + '  ' + archive,
      assets: { links: [{ name: archive, url: wrongRegistry ? 'https://other.invalid/' + archive : file }] }
    }
    if (url === project + '/releases/v0.3.0') {
      return new Response(null, { status: 404 })
    }
    if (url === project + '/releases/' + release.tag_name) {
      return Response.json(release)
    }
    if (url === project + '/releases?per_page=50&page=1') {
      return Response.json([{ tag_name: 'mobile-v3.0.0' }, { tag_name: 'carnet-v1.0.0-beta.1' },
        { tag_name: 'v1.0.0-rc.1' }, { tag_name: 'v1.0.0', upcoming_release: true }], { headers: { 'x-next-page': '2' } })
    }
    if (url === project + '/releases?per_page=50&page=2') {
      return Response.json([release])
    }
    assert.equal(url, file)
    downloads++
    return new Response(damaged ? 'incomplet' : new Uint8Array(bytes))
  })

  const calls: string[] = []
  const os: System = {
    unitDirectory: join(root, 'units'),
    run(command, args) {
      calls.push([command, ...args].join(' '))
      return ''
    }
  }
  const install = () => setup(['https://carnet.example.org/', target, '--version', '0.3.0', '--service'], os)
  const upgrade = () => setup(['--upgrade', target], os)
  await install()
  assert.equal(readFileSync(join(root, 'units/carnet.service'), 'utf8'), serviceUnit(target))
  assert.deepEqual(calls, ['systemctl --user show-environment', 'systemctl --user daemon-reload',
    'systemctl --user enable --now carnet.service', 'loginctl enable-linger'])
  calls.length = 0
  await assert.rejects(install, /existe déjà/)
  await upgrade()
  assert.equal(downloads, 1)
  assert.deepEqual(calls, [])
  const env = readFileSync(join(target, '.env'), 'utf8')
  const settings = parseEnv(env)
  assert.equal(settings.CAFELATTE_PUBLIC_ORIGIN, 'https://carnet.example.org')
  assert.match(settings.CAFELATTE_SECRET!, /^[a-f0-9]{64}$/)
  assert.equal(settings.NITRO_HOST, '127.0.0.1')
  const file = '.data/cafe-latte.sqlite'
  const db = new DatabaseSync(join(target, file))
  db.prepare('INSERT INTO items VALUES (?,?,?,?,?)').run('prof@example.org', 'lesson', 1, 0, '{}')
  db.close()
  mkdirSync(join(target, '.data/files'))
  writeFileSync(join(target, '.data/files/1234'), 'Document')
  writeFileSync(join(target, '.env'), env + '\nCAFELATTE_ANNUAL_RESET=false\n')
  const configured = readFileSync(join(target, '.env'), 'utf8')
  version = '0.4.0'
  writeFileSync(join(target, '.env'), configured + 'CAFELATTE_SQLITE_PATH=/srv/other.sqlite\n')
  await assert.rejects(upgrade(), /chemin SQLite/)
  writeFileSync(join(target, '.env'), configured)
  wrongRegistry = true
  await assert.rejects(upgrade(), /archive du carnet est absente/)
  wrongRegistry = false
  assert.equal(downloads, 1)
  damaged = true
  await assert.rejects(upgrade, /SHA-256/)
  damaged = false
  await assert.rejects(upgrade, /ne correspond pas/)
  bytes = pack(version, [...revisions, { name: 'failure', sql: 'DELETE FROM items; INVALID SQL' }])
  calls.length = 0
  await assert.rejects(upgrade, /syntax error/)
  assert.deepEqual(calls, ['systemctl --user stop carnet.service', 'systemctl --user start carnet.service'])
  assert.deepEqual(readdirSync(root).sort(), ['archive', 'carnet', 'units'])
  bytes = pack(version, revisions)
  calls.length = 0
  await upgrade()
  assert.deepEqual(calls, ['systemctl --user stop carnet.service', 'systemctl --user start carnet.service'])
  await setup(['--upgrade', target, '--version', version], os)
  assert.equal(readFileSync(join(target, 'server/VERSION'), 'utf8'), version)
  const backup = readdirSync(root).find(name => name.startsWith('carnet.backup-v0.3.0-'))
  assert.ok(backup)
  for (const dir of [target, join(root, backup)]) {
    assert.equal(readFileSync(join(dir, '.env'), 'utf8'), configured)
    assert.equal(readFileSync(join(dir, '.data/files/1234'), 'utf8'), 'Document')
    if (process.platform !== 'win32') {
      assert.equal(statSync(join(dir, '.env')).mode & 0o777, 0o600)
    }
    const saved = new DatabaseSync(join(dir, file), { readOnly: true })
    try {
      assert.equal(saved.prepare('SELECT id FROM items').get()?.id, 'lesson')
      assert.equal(saved.prepare('SELECT COUNT(*) AS n FROM schema_migrations').get()?.n,
        dir === target ? revisions.length : revisions.length - 1)
    }
    finally {
      saved.close()
    }
  }
  version = '0.3.0'
  await assert.rejects(upgrade, /refusé/)
})

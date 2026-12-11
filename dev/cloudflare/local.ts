/**
 * Start the website and notebook against local Cloudflare bindings. Dev mode runs the Nuxt
 * development servers. Preview builds the deployable assets before launching Wrangler
 * locally. Both use the same local D1 migration source.
 */
import { randomBytes } from 'node:crypto'
import { spawn, spawnSync, type ChildProcess } from 'node:child_process'
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { setTimeout as delay } from 'node:timers/promises'
import { fileURLToPath } from 'node:url'

const cloudflareDir = fileURLToPath(new URL('.', import.meta.url))
const root = resolve(cloudflareDir, '../..')
process.chdir(root)
const mode = process.argv[2]
if (mode !== 'dev' && mode !== 'preview') {
  throw Error('Usage : pnpm dev:cloudflare | pnpm preview:cloudflare')
}

const site = 'http://localhost:8787'
const carnet = 'http://localhost:8788'
const env = { ...process.env, CAFELATTE_SITE_ORIGIN: site, CAFELATTE_CARNET_ORIGIN: carnet, CAFELATTE_PUBLIC_ORIGIN: carnet }
const wrangler = resolve('node_modules/wrangler/bin/wrangler.js')
const config = resolve(cloudflareDir, 'carnet.jsonc')
const state = resolve('.cloudflare/state')

/** Run preparation in order before either server starts accepting requests. */
function run(cwd: string, ...args: string[]) {
  const result = spawnSync(process.execPath, args, { cwd, env, stdio: 'inherit' })
  if (result.error) {
    throw result.error
  }
  if (result.status !== 0) {
    process.exit(result.status ?? 1)
  }
}

// Only create the local key when absent, preserving operator-supplied test credentials.
const secrets = resolve(cloudflareDir, '.dev.vars')
const existing = existsSync(secrets) ? readFileSync(secrets, 'utf8') : ''
if (!/^\s*(?:export\s+)?CAFELATTE_SECRET\s*=/m.test(existing)) {
  const key = randomBytes(32).toString('hex')
  writeFileSync(secrets, (existing && !existing.endsWith('\n') ? '\n' : '') + 'CAFELATTE_SECRET=' + key + '\n', {
    flag: existing || existsSync(secrets) ? 'a' : 'wx', mode: 0o600
  })
}
run('carnet', 'scripts/prepare-migrations.ts')
run(cloudflareDir, wrangler, 'd1', 'migrations', 'apply', 'DATABASE', '--local', '--config', config, '--persist-to', state)

const children = new Set<ChildProcess>()
let stopping = false
function stop(code: number) {
  if (stopping) {
    return
  }
  stopping = true
  process.exitCode = code
  for (const child of children) {
    child.kill('SIGTERM')
  }
  setTimeout(() => {
    for (const child of children) {
      child.kill('SIGKILL')
    }
  }, 5000).unref()
}
process.once('SIGINT', () => stop(0))
process.once('SIGTERM', () => stop(0))

function serve(cwd: string, args: string[]) {
  const child = spawn(process.execPath, args, { cwd, env, stdio: 'inherit' })
  children.add(child)
  child.once('error', (error) => {
    console.error(error.message)
    stop(1)
  })
  child.once('exit', (code) => {
    children.delete(child)
    stop(code ?? 1)
  })
}

if (mode === 'preview') {
  for (const [app, command] of [['carnet', 'build'], ['vitrine', 'generate']]) {
    run(app, 'node_modules/nuxt/bin/nuxt.mjs', command, '--extends', resolve(cloudflareDir, app))
  }
}
for (const [app, port] of [['carnet', '8788'], ['vitrine', '8787']]) {
  if (mode === 'dev') {
    serve(app, ['node_modules/nuxt/bin/nuxt.mjs', 'dev', '--extends', resolve(cloudflareDir, app),
      '--host', 'localhost', '--port', port, '--strictPort', '--no-takeover', '--no-fork'])
  }
  else {
    const notebook = app === 'carnet'
    const manifest = notebook ? config : resolve(cloudflareDir, 'vitrine/assets.jsonc')
    serve(cloudflareDir, [wrangler, 'dev', '--local', '--config', manifest, '--port', port,
      '--inspector-port', notebook ? '9230' : '9231', '--persist-to', state])
    // Wrangler also picks internal sockets. Wait for D1 to be available before starting a second runtime.
    if (notebook) {
      const deadline = Date.now() + 60000
      while (!stopping) {
        const response = await fetch(carnet + '/api/instance', { signal: AbortSignal.timeout(1000) }).catch(() => null)
        if (response?.ok) {
          break
        }
        if (Date.now() >= deadline) {
          console.error('Le carnet local ne répond pas sur ' + carnet)
          stop(1)
          break
        }
        await delay(150)
      }
      if (stopping) {
        break
      }
    }
  }
}

/**
 * Launch the notebook with local settings. The teacher test workspace shares the source
 * while keeping its session data and generated Nuxt files separate.
 */
import { spawn } from 'node:child_process'
import { randomBytes, randomUUID } from 'node:crypto'
import {
  chmodSync,
  existsSync,
  linkSync,
  lstatSync,
  mkdirSync,
  readFileSync,
  realpathSync,
  renameSync,
  symlinkSync,
  unlinkSync,
  writeFileSync
} from 'node:fs'
import { join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'

import loadConfig from '../cafe-latte.config.ts'
import { mailDriver } from '../server/email/mailer.ts'

const root = fileURLToPath(new URL('../', import.meta.url))
const args = process.argv.slice(2)
if (
  new Set(args).size !== args.length
    || args.filter(arg => ['--dev', '--teacher'].includes(arg)).length > 1
    || args.some(arg => !['--dev', '--teacher', '--billing-test'].includes(arg))
) {
  console.error('Usage : node scripts/dev-local.ts [--dev | --teacher] [--billing-test]')
  process.exit(2)
}
const standard = !args.includes('--teacher')
if (standard && existsSync(join(root, '.env'))) {
  process.loadEnvFile(join(root, '.env'))
}
const config = loadConfig()
const billingTest = args.includes('--billing-test')
if (billingTest && (!config.billing.webKey.startsWith('rcb_sb_') || !config.billing.projectId || !config.billing.secretKey)) {
  console.error('Le test RevenueCat exige un projet, une clé serveur v2 et une clé Web Billing sandbox (rcb_sb_).')
  process.exit(2)
}
const appPort = standard ? 3000 : 3027
const appHost = standard ? 'localhost' : '127.0.0.1'
const appOrigin = 'http://' + appHost + ':' + appPort
const state = join(root, '.data', 'teacher' + (billingTest ? '-billing-test' : ''))

function hasCode(error: unknown, code: string) {
  return error instanceof Error && 'code' in error && error.code === code
}

// Linking the finished file keeps concurrent or interrupted starts from replacing the key.
function secret(file: string) {
  if (!existsSync(file)) {
    const draft = file + '.' + randomUUID()
    writeFileSync(draft, randomBytes(32).toString('hex'), { mode: 0o600, flag: 'wx' })
    try {
      linkSync(draft, file)
    }
    catch (e) {
      if (!hasCode(e, 'EEXIST')) {
        throw e
      }
    }
    finally {
      unlinkSync(draft)
    }
  }
  chmodSync(file, 0o600)
  const value = readFileSync(file, 'utf8').trim()
  if (!/^[0-9a-f]{64}$/.test(value)) {
    throw new Error('La clé locale enregistrée est illisible.')
  }
  return value
}

function nuxtWorkspace() {
  // Each mode has its own Nuxt dev lock and generated files, and watches the same source.
  const workspace = join(state, 'workspace')
  mkdirSync(workspace, { recursive: true, mode: 0o700 })
  for (const name of ['app', 'server', 'shared', 'public', 'node_modules', 'types', 'cafe-latte.config.ts']) {
    const target = join(root, name),
      alias = join(workspace, name)
    if (!existsSync(target)) {
      continue
    }
    const type = name.endsWith('.ts') ? 'file' : process.platform === 'win32' ? 'junction' : 'dir'
    try {
      symlinkSync(target, alias, type)
    }
    catch (e) {
      if (!hasCode(e, 'EEXIST') || !lstatSync(alias).isSymbolicLink()) {
        throw e
      }
      if (existsSync(alias) && realpathSync(alias) === realpathSync(target)) {
        continue
      }
      // Refresh generated links atomically when an existing development instance moves.
      const replacement = alias + '.' + randomUUID()
      symlinkSync(target, replacement, type)
      renameSync(replacement, alias)
    }
  }
  const from = relative(workspace, join(root, 'nuxt.config')).split('\\').join('/')
  writeFileSync(
    join(workspace, 'nuxt.config.ts'),
    [
      'import base from ' + JSON.stringify(from),
      'export default defineNuxtConfig({ ...base, vite: { ...base.vite, cacheDir: ".nuxt/vite-cache" } })',
      ''
    ].join('\n')
  )
  const { imports } = JSON.parse(readFileSync(join(root, 'package.json'), 'utf8'))
  writeFileSync(join(workspace, 'package.json'), JSON.stringify({
    name: 'cafe-latte-dev',
    private: true,
    type: 'module',
    imports
  }))
  return workspace
}

let child: ReturnType<typeof spawn> | undefined
let stopping: Promise<void> | undefined
async function stop() {
  if (stopping) {
    return stopping
  }
  stopping = (async () => {
    if (child && child.exitCode === null && child.signalCode === null) {
      const ended = new Promise(resolve => child!.once('exit', resolve))
      child.kill('SIGTERM')
      const timeout = setTimeout(() => child?.kill('SIGKILL'), 5000).unref()
      await ended
      clearTimeout(timeout)
    }
  })()
  return stopping
}

try {
  const cli = join(root, 'node_modules', 'nuxt', 'bin', 'nuxt.mjs')
  if (!existsSync(cli)) {
    throw new Error('Installez les dépendances avec pnpm install.')
  }
  mkdirSync(state, { recursive: true, mode: 0o700 })
  chmodSync(state, 0o700)
  const cafeSecret = config.secret || secret(join(state, '.env.cafe-secret'))
  const preset = join(state, 'portal.txt')
  const workspace = standard ? root : nuxtWorkspace()
  const env: NodeJS.ProcessEnv = {
    ...process.env,
    HOST: appHost,
    PORT: String(appPort),
    NUXT_TELEMETRY_DISABLED: '1',
    CAFELATTE_SECRET: cafeSecret,
    CAFELATTE_BILLING_MODE: billingTest ? 'revenuecat' : 'free',
    CAFELATTE_REVENUECAT_ENVIRONMENT: 'sandbox',
    CAFELATTE_PUBLIC_ORIGIN: (standard && config.url) || appOrigin,
    CAFELATTE_PRONOTE_DEFAULT_PORTAL:
      config.pronote.defaultPortal || (existsSync(preset) ? readFileSync(preset, 'utf8').trim() : ''),
    CAFELATTE_SQLITE_PATH: (standard && !billingTest && process.env.CAFELATTE_SQLITE_PATH) || join(state, 'cafe-latte.sqlite')
  }
  const billing = loadConfig(env).billing
  if (billing.mode !== 'free' && (!billingTest || billing.environment !== 'sandbox' || !billing.webKey.startsWith('rcb_sb_'))) {
    throw new Error('Utilisez --billing-test avec le bac à sable RevenueCat pour tester les abonnements.')
  }
  child = spawn(
    process.execPath,
    [cli, 'dev', '--host', appHost, '--port', String(appPort), '--strictPort', '--no-takeover', '--no-fork'],
    { cwd: workspace, env, stdio: 'inherit' }
  )
  const signaled = () => {
    void stop()
  }
  process.once('SIGINT', signaled)
  process.once('SIGTERM', signaled)
  console.log('Café Latte · ' + appOrigin)
  if (billingTest) {
    console.log('Les abonnements utilisent le bac à sable RevenueCat.')
  }
  if (mailDriver(config.email, false, true) === 'dev-console') {
    console.log('Les codes de connexion apparaissent dans ce terminal.')
  }
  const code = await new Promise<number>((resolve, reject) => {
    child!.once('error', reject)
    child!.once('exit', (code, signal) =>
      resolve(code ?? (signal === 'SIGTERM' || signal === 'SIGINT' ? 0 : 1))
    )
  })
  process.exitCode = code
  await stop()
}
catch (error) {
  if (hasCode(error, 'EADDRINUSE')) {
    console.error('Le port de développement est déjà occupé. Arrêtez le lancement précédent puis réessayez.')
  }
  else {
    console.error(error instanceof Error ? error.message : 'Le serveur de développement n’a pas démarré.')
  }
  process.exitCode = 1
  await stop()
}

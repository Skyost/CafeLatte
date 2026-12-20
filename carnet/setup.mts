/** Standalone Node installer. Keep imports limited to built-ins until the archive has been verified. */
import { execFileSync } from 'node:child_process'
import { createHash, randomBytes } from 'node:crypto'
import { chmodSync, cpSync, lstatSync, mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { homedir, userInfo } from 'node:os'
import { basename, dirname, join, resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
import { parseArgs, parseEnv } from 'node:util'

export const projectId = 22356
export const forge = 'https://forge.apps.education.fr'
export const tagPrefix = 'v'
const legacyTagPrefix = 'carnet-v'
export const packageName = 'cafe-latte-carnet'
export const archive = packageName + '.tar.gz'
const api = forge + '/api/v4/projects/' + projectId
export const stable = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/
const database = '.data/cafe-latte.sqlite'
const usage = 'node setup.mts <https://carnet.exemple.fr | --upgrade> [dossier] [--version X.Y.Z] [--service]'

/** Commands and paths of the user's systemd manager, replaced in tests. */
export interface System {
  run(command: string, args: string[]): string
  unitDirectory: string
}

const system: System = {
  run: (command, args) => execFileSync(command, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }),
  get unitDirectory() {
    return join(process.env.XDG_CONFIG_HOME || join(homedir(), '.config'), 'systemd/user')
  }
}

interface Release {
  tag_name: string
  upcoming_release?: boolean
  description: string
  assets: { links: { name: string, url: string }[] }
}

/** GitLab stores both public files under the bare version, without the Git tag prefix. */
export function packageUrl(version: string, filename: string) {
  return `${api}/packages/generic/${packageName}/${version}/${filename}`
}

/** Only a missing release can fall back to the former notebook tag. */
async function download(url: string, fallback?: string): Promise<Response> {
  const response = await fetch(url, { signal: AbortSignal.timeout(90_000) })
  if (response.status === 404 && fallback) {
    return download(fallback)
  }
  if (!response.ok) {
    throw new Error(`La Forge a répondu HTTP ${response.status} pour ${url}.`)
  }
  return response
}

/** Accept published stable versions only, including notebook releases up to 0.3.0. */
function releaseVersion({ tag_name: tag, upcoming_release: upcoming }: Release) {
  const prefix = tag.startsWith(legacyTagPrefix) ? legacyTagPrefix : tagPrefix
  const version = tag.slice(prefix.length)
  return !upcoming && tag.startsWith(prefix) && stable.test(version) ? version : undefined
}

/** Resolve a pinned release or the first stable release in GitLab's publication order. */
async function findRelease(version?: string) {
  const endpoint = api + '/releases'
  if (version) {
    const response = await download(`${endpoint}/${tagPrefix}${version}`, `${endpoint}/${legacyTagPrefix}${version}`)
    const release: Release = await response.json()
    if (releaseVersion(release) === version) {
      return { release, version }
    }
  }
  else {
    for (let page = 1; ; page++) {
      const response = await download(`${endpoint}?per_page=50&page=${page}`)
      const releases: Release[] = await response.json()
      for (const release of releases) {
        const version = releaseVersion(release)
        if (version) {
          return { release, version }
        }
      }
      if (!response.headers.get('x-next-page')) {
        break
      }
    }
  }
  throw new Error('Aucune version stable du carnet ne correspond à la demande sur La Forge.')
}

/** Only accept the expected registry link and a single digest in the release notes. */
async function verifiedArchive(release: Release, version: string) {
  const url = packageUrl(version, archive)
  if (!release.assets.links.some(link => link.name === archive && link.url === url)) {
    throw new Error('L’archive du carnet est absente de cette publication.')
  }
  const hashes = release.description.split(/\r?\n/).filter(line => line.endsWith('  ' + archive))
  if (hashes.length !== 1 || !/^[a-f0-9]{64} {2}/.test(hashes[0]!)) {
    throw new Error('Empreinte SHA-256 absente ou ambiguë dans les notes de version.')
  }
  const bytes = Buffer.from(await (await download(url)).arrayBuffer())
  if (createHash('sha256').update(bytes).digest('hex') + '  ' + archive !== hashes[0]) {
    throw new Error('L’empreinte SHA-256 de l’archive est incorrecte.')
  }
  return bytes
}

const stat = (path: string) => lstatSync(path, { throwIfNoEntry: false })

/** The installer only owns archive installations with the default, local SQLite and file stores. */
function installedVersion(directory: string) {
  if (!stat(directory)?.isDirectory() || !stat(join(directory, 'server'))?.isDirectory()
    || !stat(join(directory, 'public'))?.isDirectory()
    || !['server/index.mjs', 'server/VERSION', 'public/carnet-offline.js', '.env.example'].every(file => stat(join(directory, file))?.isFile())) {
    throw new Error('Installation du carnet absente ou incomplète.')
  }
  const version = readFileSync(join(directory, 'server/VERSION'), 'utf8').trim()
  if (!stable.test(version)) {
    throw new Error('Version installée non reconnue.')
  }
  return version
}

/** Reject missing secrets or external databases before touching an existing installation. */
function checkStorage(directory: string) {
  const env = join(directory, '.env')
  if (!stat(env)?.isFile() || !stat(join(directory, '.data'))?.isDirectory() || !stat(join(directory, database))?.isFile()) {
    throw new Error('Le dossier doit contenir un fichier .env et une base .data/cafe-latte.sqlite.')
  }
  const settings = parseEnv(readFileSync(env, 'utf8'))
  if ((settings.CAFELATTE_SECRET?.length ?? 0) < 32 || (settings.CAFELATTE_SQLITE_PATH || database) !== database) {
    throw new Error('Vérifiez CAFELATTE_SECRET et le chemin SQLite local dans .env.')
  }
}

/** Generate the instance secret once. No account or mail provider is provisioned at install time. */
function initialize(directory: string, origin: string) {
  const template = readFileSync(join(directory, '.env.example'), 'utf8')
  const env = template.replace(/^CAFELATTE_SECRET=$/m, 'CAFELATTE_SECRET=' + randomBytes(32).toString('hex'))
    .replace(/^CAFELATTE_PUBLIC_ORIGIN=$/m, 'CAFELATTE_PUBLIC_ORIGIN=' + origin)
  mkdirSync(join(directory, '.data'), { mode: 0o700 })
  writeFileSync(join(directory, '.env'),
    'NODE_ENV=production\nNITRO_HOST=127.0.0.1\nNITRO_PORT=3000\nCAFELATTE_TRUSTED_PROXIES=1\n' + env,
    { flag: 'wx', mode: 0o600 })
}

/** A user unit needs no administrator rights. One unit per installation directory. */
export function serviceName(directory: string) {
  return basename(directory).replace(/[^\w.-]/g, '-') + '.service'
}

export function serviceUnit(directory: string, node = process.execPath) {
  return `[Unit]
Description=Café Latte (carnet)
After=network-online.target

[Service]
WorkingDirectory=${directory}
ExecStart="${node}" --env-file=.env server/index.mjs
Restart=on-failure

[Install]
WantedBy=default.target
`
}

/** Only manage a unit that this script wrote for this directory. */
function managedService(directory: string, os: System) {
  const file = join(os.unitDirectory, serviceName(directory))
  return stat(file)?.isFile() && readFileSync(file, 'utf8').includes(`\nWorkingDirectory=${directory}\n`)
}

function systemctl(os: System, ...args: string[]) {
  os.run('systemctl', ['--user', ...args])
}

/** Without lingering, the user's services stop at logout. Some systems require an administrator to allow it. */
function installService(directory: string, os: System) {
  const name = serviceName(directory)
  mkdirSync(os.unitDirectory, { recursive: true })
  writeFileSync(join(os.unitDirectory, name), serviceUnit(directory))
  systemctl(os, 'daemon-reload')
  systemctl(os, 'enable', '--now', name)
  try {
    os.run('loginctl', ['enable-linger'])
  }
  catch {
    console.warn('Le service s’arrêtera à la déconnexion. Pour le garder actif, un administrateur peut lancer : sudo loginctl enable-linger ' + userInfo().username)
  }
  console.log(`Service ${name} démarré. Suivi : systemctl --user status ${name} · Journal : journalctl --user -u ${name} -f`)
}

/** Only switch directories once the new code can open and migrate a private copy of the old data. */
export async function setup(args: string[], os = system) {
  const { values, positionals } = parseArgs({
    args, allowPositionals: true,
    options: { upgrade: { type: 'boolean' }, version: { type: 'string' }, service: { type: 'boolean' }, help: { type: 'boolean' } }
  })
  if (values.help) {
    console.log(usage)
    return
  }
  const origin = values.upgrade ? null : URL.parse(positionals.shift() ?? '')
  const [directory = 'cafe-latte', ...extra] = positionals
  if (extra.length || !directory || (values.version !== undefined && !stable.test(values.version))
    || (!values.upgrade && (!origin || origin.protocol !== 'https:' || origin.href !== origin.origin + '/'))) {
    throw new Error(usage)
  }
  const target = resolve(directory)
  let current
  if (values.upgrade) {
    current = installedVersion(target)
    checkStorage(target)
  }
  else if (stat(target)) {
    throw new Error(`${target} existe déjà. Pour mettre à jour le carnet, utilisez --upgrade.`)
  }

  const managed = current !== undefined && managedService(target, os)
  if (values.service && !managed) {
    try {
      systemctl(os, 'show-environment')
    }
    catch {
      throw new Error('systemd est indisponible pour ce compte. Relancez sans --service et démarrez le carnet à la main.')
    }
  }

  const { release, version } = await findRelease(values.version)
  if (current === version) {
    console.log(`Le carnet est déjà à jour (v${version}).`)
    if (values.service && !managed) {
      installService(target, os)
    }
    return
  }
  if (current && current.localeCompare(version, 'en', { numeric: true }) > 0) {
    throw new Error(`Retour de v${current} à v${version} refusé. Restaurez une sauvegarde complète.`)
  }
  const bytes = await verifiedArchive(release, version)
  const stage = mkdtempSync(join(dirname(target), '.cafe-latte-'))
  let stopped = false
  try {
    execFileSync('tar', ['-xzf', '-', '-C', stage, '--no-same-owner'], { input: bytes })
    if (installedVersion(stage) !== version || stat(join(stage, '.env')) || stat(join(stage, '.data'))) {
      throw new Error('Le contenu de l’archive ne correspond pas à la version demandée.')
    }
    if (current) {
      if (managed) {
        // Copy a database that no process writes to. The service restarts in finally, on either directory.
        systemctl(os, 'stop', serviceName(target))
        stopped = true
      }
      cpSync(join(target, '.env'), join(stage, '.env'))
      chmodSync(join(stage, '.env'), 0o600)
      cpSync(join(target, '.data'), join(stage, '.data'), {
        recursive: true,
        filter(path) {
          if (stat(path)?.isSymbolicLink()) {
            throw new Error('La mise à jour automatique nécessite un dossier .data sans lien symbolique.')
          }
          return true
        }
      })
    }
    else {
      initialize(stage, origin!.origin)
    }
    const { openNotebook } = await import(pathToFileURL(join(stage, 'database/sqlite.ts')).href)
    const db = openNotebook(join(stage, database))
    try {
      if (db.prepare('PRAGMA quick_check').get()?.quick_check !== 'ok') {
        throw new Error('La vérification SQLite a échoué.')
      }
    }
    finally {
      db.close()
    }
    checkStorage(stage)
    if (current) {
      const backup = `${target}.backup-v${current}-${Date.now()}`
      renameSync(target, backup)
      try {
        renameSync(stage, target)
      }
      catch (error) {
        renameSync(backup, target)
        throw error
      }
      console.log('Ancienne installation sauvegardée dans ' + backup)
    }
    else {
      renameSync(stage, target)
      console.log('Configurez la messagerie et les coordonnées de l’instance dans ' + join(target, '.env'))
    }
  }
  finally {
    rmSync(stage, { recursive: true, force: true })
    if (stopped) {
      try {
        systemctl(os, 'start', serviceName(target))
      }
      catch {
        console.error(`Le service n’a pas redémarré. Consultez journalctl --user -u ${serviceName(target)}`)
      }
    }
  }
  console.log(`Carnet v${version} installé dans ${target}.`)
  if (values.service && !managed) {
    installService(target, os)
  }
  else if (managed) {
    console.log(`Service ${serviceName(target)} redémarré.`)
  }
  else {
    console.log('Depuis ce dossier, lancez node --env-file=.env server/index.mjs')
  }
}

if (import.meta.main) {
  try {
    await setup(process.argv.slice(2))
  }
  catch (error) {
    console.error(error instanceof Error ? error.message : error)
    process.exitCode = 1
  }
}

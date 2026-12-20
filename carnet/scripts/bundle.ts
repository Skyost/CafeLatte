/** Build the generic Node distribution independently of the maintainer's local instance. */
import { execFileSync } from 'node:child_process'
import { mkdirSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { archive } from '../setup.mts'
import manifest from '../../package.json' with { type: 'json' }

process.chdir(fileURLToPath(new URL('../', import.meta.url)))
const { version } = manifest
const env = Object.fromEntries(Object.entries(process.env)
  .filter(([name]) => !/^(CAFELATTE_|NUXT_|NITRO_|GITLAB_TOKEN$)/.test(name)))
execFileSync('pnpm', ['exec', 'nuxt', 'build', '--dotenv=.env.example'], {
  env: { ...env, NITRO_PRESET: 'node-server' }, stdio: 'inherit'
})
writeFileSync('.output/server/VERSION', version + '\n')
mkdirSync('dist', { recursive: true })
// Include the same SQLite entry point used by Nitro so setup can migrate a staging copy offline.
execFileSync('tar', ['-czf', 'dist/' + archive, '.env.example',
  '-C', '..', 'LICENSE', 'patches/pawnote-lts/LICENSE.md',
  '-C', 'carnet/server', 'database/sqlite.ts', 'database/schema.ts',
  '-C', '../.output', 'server', 'public'])
console.log(`Carnet v${version} · carnet/dist/${archive}`)

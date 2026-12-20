import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

/** Resolve generated assets from this workspace, regardless of the command's working directory. */
export const root = fileURLToPath(new URL('../../../', import.meta.url))

/** Avoid triggering file watchers for identical output. CI only compares tracked files. */
export function save(path: string, value: string | Buffer) {
  const file = join(root, path)
  const bytes = typeof value === 'string' ? Buffer.from(value) : value
  if (existsSync(file) && readFileSync(file).equals(bytes)) {
    return
  }
  if (process.argv.includes('--check')) {
    const command = typeof value === 'string' ? 'generate:shared' : 'generate:brand'
    throw new Error(`${path} is out of date. Run pnpm ${command}.`)
  }
  mkdirSync(dirname(file), { recursive: true })
  writeFileSync(file, bytes)
}

/**
 * Materialize the ordered schema revisions as SQL files for the D1 migration command. This
 * step only writes migration files.
 */
import { mkdir, writeFile } from 'node:fs/promises'
import { revisions } from '../server/database/schema.ts'

const directory = new URL('../migrations/', import.meta.url)
await mkdir(directory, { recursive: true })
for (const { name, sql } of revisions) {
  await writeFile(new URL(name, directory), sql)
}

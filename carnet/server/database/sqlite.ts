import { DatabaseSync } from 'node:sqlite'
import { mkdirSync } from 'node:fs'
import { dirname } from 'node:path'
import { revisions } from './schema.ts'

/** Open SQLite and apply outstanding schema revisions transactionally. */
export function openNotebook(file: string): DatabaseSync {
  mkdirSync(dirname(file), { recursive: true })
  const db = new DatabaseSync(file)
  try {
    db.exec('PRAGMA journal_mode=WAL; PRAGMA busy_timeout=5000')
    db.exec('CREATE TABLE IF NOT EXISTS schema_migrations (name TEXT PRIMARY KEY)')
    for (const { name, sql } of revisions) {
      db.exec('BEGIN IMMEDIATE')
      try {
        if (!db.prepare('SELECT 1 FROM schema_migrations WHERE name=?').get(name)) {
          db.exec(sql)
          db.prepare('INSERT INTO schema_migrations(name) VALUES(?)').run(name)
        }
        db.exec('COMMIT')
      }
      catch (error) {
        db.exec('ROLLBACK')
        throw error
      }
    }
    return db
  }
  catch (error) {
    db.close()
    throw error
  }
}

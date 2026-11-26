import { DatabaseSync } from 'node:sqlite'
import { mkdirSync } from 'node:fs'
import { dirname } from 'node:path'
import { revisions } from '../database/schema'
import type { H3Event } from 'h3'
import type { Database, Val } from '../utils/platform-types'

export { smtpSender } from './nodemailer'

let connection: Promise<Database> | undefined

/** Source used for per-address login throttling. Behind trusted proxies, read the address the outermost one received. */
export function clientAddress(event: H3Event) {
  const socket = event.node.req.socket?.remoteAddress || 'local'
  const hops = instanceConfig(event).trustedProxies
  if (!hops) return socket
  const forwarded = (getHeader(event, 'x-forwarded-for') || '').split(',').map(part => part.trim()).filter(Boolean)
  // Each trusted proxy appends the address it received from, so earlier entries may be forged by the client.
  return forwarded.at(-hops) || forwarded[0] || socket
}
/** Open SQLite and apply outstanding schema revisions transactionally. */
async function connect(file: string): Promise<Database> {
  mkdirSync(dirname(file), { recursive: true })
  const db = new DatabaseSync(file)
  db.exec('PRAGMA journal_mode=WAL; PRAGMA busy_timeout=5000')
  try {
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
    return {
      async batch(statements) {
        db.exec('BEGIN IMMEDIATE')
        try {
          for (const { sql, args } of statements) db.prepare(sql).run(...args)
          db.exec('COMMIT')
        }
        catch (error) {
          db.exec('ROLLBACK')
          throw error
        }
      },
      async rows<T>(sql: string, ...args: Val[]) {
        return db.prepare(sql).all(...args) as T[]
      },
      async run(sql: string, ...args: Val[]) {
        db.prepare(sql).run(...args)
      }
    }
  }
  catch (error) {
    db.close()
    throw error
  }
}
/** Share a migrated SQLite connection across requests and retry a failed first open. */
export function database(event: Pick<H3Event, 'context'>) {
  return (connection ??= connect(instanceConfig(event).sqlitePath).catch((error) => {
    connection = undefined
    throw error
  }))
}

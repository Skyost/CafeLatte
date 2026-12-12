import { createError } from 'h3'
import type { Database } from './platform-types.ts'

type LockDatabase = Pick<Database, 'rows' | 'run'>

/**
 * Keep the whole operation alive until the account lock has been released, even if a browser
 * navigates away mid-import. Scheduled tasks already await the operation and have no HTTP event.
 * The caller still receives the original rejection, independently of the background promise.
 */
export function journalLock<T>(
  event: { waitUntil?(task: Promise<unknown>): void },
  db: LockDatabase,
  email: string,
  work: () => Promise<T>,
  wait: 'none' | 'preview' | 'interactive' = 'none'
) {
  const waitMs = wait === 'interactive' ? 15_000 : wait === 'preview' ? 3_000 : 0
  const operation = runJournal(db, email, work, waitMs)
  event.waitUntil?.(operation.catch(() => {}))
  return operation
}

/** Only retry lock acquisition, never the action itself. A crashed process leaves a bounded lease. */
async function runJournal<T>(db: LockDatabase, email: string, work: () => Promise<T>, waitMs: number) {
  const nonce = crypto.randomUUID(), deadline = Date.now() + waitMs
  let pause = 200
  for (;;) {
    const now = Date.now()
    const lock = await db.rows(
      'INSERT INTO journal_runs VALUES(?,?,?) ON CONFLICT(email) DO UPDATE SET nonce=excluded.nonce,expires=excluded.expires WHERE expires<=? RETURNING nonce',
      email, nonce, now + 120_000, now
    )
    if (lock.length) {
      break
    }
    const remaining = deadline - Date.now()
    if (remaining <= 0) {
      throw createError({
        statusCode: 409,
        data: {
          code: 'journal_busy',
          message: 'Une synchronisation est en cours. Réessayez dans un instant.'
        }
      })
    }
    await new Promise(resolve => setTimeout(resolve, Math.min(pause, remaining)))
    pause = Math.min(1000, pause * 2)
  }
  try {
    return await work()
  }
  finally {
    await db.run('DELETE FROM journal_runs WHERE email=? AND nonce=?', email, nonce)
  }
}

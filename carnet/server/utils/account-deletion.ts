import type { Database } from './platform-types'

/** In-flight work may commit only while its original notebook still exists, even after re-registration. */
export function accountWriteGuard(id: unknown) {
  return typeof id === 'string'
    ? [{ sql: 'INSERT INTO notebook_write_guard SELECT 1 WHERE NOT EXISTS(SELECT 1 FROM notebook_accounts WHERE id=?)', args: [id] }]
    : []
}

/**
 * Revoke the account’s sessions and erase its notebook records in one database
 * batch. Old session digests are retained until expiry so devices can identify
 * an erased notebook. Physical attachment removal is queued for cleanup.
 */
export async function eraseAccount(db: Database, email: string) {
  const tables = [
    'teacher_pending', 'teacher_windows', 'teacher_course_pairs', 'teacher_device_leases', 'teacher_links',
    'journal_links', 'journal_pairs', 'journal_runs', 'calendar_attempts', 'feed_aliases', 'feeds',
    'items', 'item_changes', 'lesson_files', 'billing', 'revenuecat_accounts', 'challenges', 'sessions', 'notebook_accounts'
  ]
  await db.batch([
    { sql: 'INSERT OR IGNORE INTO erased_sessions SELECT digest,expires FROM sessions WHERE email=?', args: [email] },
    { sql: 'DELETE FROM teacher_challenges WHERE owner IN (SELECT digest FROM sessions WHERE email=?)', args: [email] },
    ...tables.map(table => ({ sql: 'DELETE FROM ' + table + ' WHERE email=?', args: [email] }))
  ])
}

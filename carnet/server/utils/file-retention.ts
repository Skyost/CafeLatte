import type { Database } from './platform-types'

/**
 * Queue removal of stored files with no references in live items, including
 * homework and additional content blocks. The grace period is measured from
 * file creation so an upload can finish before its item is saved.
 *
 * @param now - Current Unix time in milliseconds.
 * @param email - Limit the scan to this account during upload. Scheduled cleanup
 * can omit it to scan all accounts.
 */
export async function pruneUnreferencedFiles(db: Database, now: number, unusedFileHours: number, email?: string) {
  await db.run(
    `DELETE FROM lesson_files WHERE created<? ${email ? 'AND email=?' : ''} AND NOT EXISTS (
    SELECT 1 FROM items i, json_each(i.data,'$.attachments') a
    WHERE i.email=lesson_files.email AND i.deleted=0 AND json_extract(a.value,'$.fileId')=lesson_files.file_id) AND NOT EXISTS (
    SELECT 1 FROM items i, json_each(json_array(json_extract(i.data,'$.additionalContents'),json_extract(i.data,'$.assignments'))) lists, json_each(lists.value) b, json_each(b.value,'$.attachments') a
    WHERE i.email=lesson_files.email AND i.deleted=0 AND json_extract(a.value,'$.fileId')=lesson_files.file_id)
    `,
    now - unusedFileHours * 3_600_000,
    ...(email ? [email] : [])
  )
}

/**
 * Drain queued physical deletions in batches. Remove a queue entry only after
 * the object store accepts the deletion. Failed work is available for a retry.
 * @param budgetMs - Time budget checked between batches.
 * @param ownerPrefix - Restrict draining to the storage namespace of one account.
 */
export async function deleteDiscardedFiles(db: Database, deleteObjects: (keys: string[]) => Promise<void>, budgetMs = 20_000, ownerPrefix?: string) {
  const started = Date.now()
  do {
    const queued = await db.rows<{ object_key: string }>(
      'SELECT object_key FROM discarded_files' + (ownerPrefix ? ' WHERE object_key GLOB ?' : '') + ' LIMIT 500',
      ...(ownerPrefix ? [ownerPrefix + '/*'] : [])
    )
    if (!queued.length) {
      return
    }
    const keys = queued.map(row => row.object_key)
    await deleteObjects(keys)
    await db.run('DELETE FROM discarded_files WHERE object_key IN (SELECT value FROM json_each(?))', JSON.stringify(keys))
  } while (Date.now() - started < budgetMs)
}

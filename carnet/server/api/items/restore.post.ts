import { database } from '#platform'
import { archiveFiles, validateArchiveItems, type NotebookArchive } from '../../../shared/notebook-archive'

/**
 * Restore up to 100 portable records in one request. Referenced bytes must
 * already belong to this account. Active records take precedence, ordinary
 * deletions can be restored, and annual-reset tombstones are counted as erased.
 * A retry of an already restored page leaves those records intact.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  await requireSubscription(event, email)
  const rows: NotebookArchive['items'] = event.context.input?.items
  if (!Array.isArray(rows) || !rows.length || rows.length > 100) {
    problem(400, 'Lot de restauration invalide.')
  }
  try {
    validateArchiveItems(rows)
  }
  catch { problem(400, 'La sauvegarde contient une fiche invalide.') }
  const db = await database(event)
  const preserved = await db.rows<{ id: string, deleted: number }>(
    `SELECT id,deleted FROM items WHERE email=? AND id IN (SELECT value FROM json_each(?))
     AND (deleted=0 OR json_extract(data,'$.annualReset') IS 1)`,
    email, JSON.stringify(rows.map(row => row.id))
  )
  const skipped = new Set(preserved.map(row => row.id))
  let erased = preserved.filter(row => row.deleted).length
  const pending = rows.filter(row => !skipped.has(row.id))
  if (!pending.length) {
    return { restored: 0, erased }
  }
  const ids = [...archiveFiles(pending)]
  if (ids.length) {
    if (!await hasLessonFiles(db, email, ids)) {
      problem(400, 'Une pièce jointe reste à transférer.')
    }
  }
  const restored = await db.rows<{ id: string }>(
    `INSERT INTO items(email,id,revision,deleted,data)
     SELECT ?,json_extract(value,'$.id'),1,0,json_extract(value,'$.data') FROM json_each(?) WHERE true
     ON CONFLICT(email,id) DO UPDATE SET revision=items.revision+1,deleted=0,data=excluded.data
     WHERE items.deleted=1 AND json_extract(items.data,'$.annualReset') IS NOT 1 RETURNING id`,
    email, JSON.stringify(pending)
  )
  if (restored.length < pending.length) {
    // Count only entries that a concurrent cleanup prevented this request from restoring.
    const written = new Set(restored.map(row => row.id))
    const remaining = pending.filter(row => !written.has(row.id)).map(row => row.id)
    const [cleared] = await db.rows<{ count: number }>(
      `SELECT count(*) AS count FROM items WHERE email=? AND deleted=1 AND json_extract(data,'$.annualReset') IS 1
       AND id IN (SELECT value FROM json_each(?))`,
      email, JSON.stringify(remaining)
    )
    erased += cleared!.count
  }
  return { restored: restored.length, erased }
})

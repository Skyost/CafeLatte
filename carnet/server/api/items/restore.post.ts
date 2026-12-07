import { database } from '#platform'
import { archiveFiles, validateArchiveItems, type NotebookArchive } from '../../../shared/notebook-archive'

/** Merge one bounded archive page atomically, preserving active items and advancing change cursors. */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  await requireSubscription(event, email)
  const rows: NotebookArchive['items'] = event.context.input?.items
  if (!Array.isArray(rows) || !rows.length || rows.length > 100) problem(400, 'Lot de restauration invalide.')
  try {
    validateArchiveItems(rows)
  }
  catch { problem(400, 'La sauvegarde contient une fiche invalide.') }
  const db = await database(event)
  const ids = [...archiveFiles(rows)]
  if (ids.length) {
    if (!await hasLessonFiles(db, email, ids)) problem(400, 'Une pièce jointe reste à transférer.')
  }
  const restored = await db.rows<{ id: string }>(
    `INSERT INTO items(email,id,revision,deleted,data)
     SELECT ?,json_extract(value,'$.id'),1,0,json_extract(value,'$.data') FROM json_each(?) WHERE true
     ON CONFLICT(email,id) DO UPDATE SET revision=items.revision+1,deleted=0,data=excluded.data
     WHERE items.deleted=1 RETURNING id`,
    email, JSON.stringify(rows)
  )
  return { restored: restored.length }
})

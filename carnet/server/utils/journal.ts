import type { Assignment } from '../../shared/assignments'
import { validateItem, type PlannerItem } from '../../shared/planner'
import {
  journalText,
  type JournalConflict,
  type JournalField
} from '../../shared/journal'
import type { Database } from './platform-types'

interface Link {
  item_id: string
  field: JournalField
  base: string
  observed: string
  native_base?: string | null
  native_observed?: string | null
  assignment_base?: string | null
  assignments?: string | null
  conflict: number
}
/** Serialize journal work for an account and release the lock when the callback finishes. */
export async function journalLock<T>(db: Database, email: string, work: () => Promise<T>, waitMs = 0) {
  const nonce = crypto.randomUUID(), deadline = Date.now() + waitMs
  for (;;) {
    const now = Date.now()
    const lock = await db.rows(
      'INSERT INTO journal_runs VALUES(?,?,?) ON CONFLICT(email) DO UPDATE SET nonce=excluded.nonce,expires=excluded.expires WHERE expires<=? RETURNING nonce',
      email, nonce, now + 120000, now
    )
    if (lock.length) break
    if (now >= deadline) throw createError({
      statusCode: 409,
      data: {
        code: 'journal_busy',
        message: 'Une synchronisation est en cours. Réessayez dans un instant.'
      }
    })
    await new Promise(resolve => setTimeout(resolve, 300))
  }
  try {
    return await work()
  }
  finally {
    await db.run('DELETE FROM journal_runs WHERE email=? AND nonce=?', email, nonce)
  }
}
/** Read an active lesson belonging to the account before a journal operation. */
export async function journalItem(db: Database, email: string, id: string) {
  const [row] = await db.rows<{ revision: number, data: string }>(
    'SELECT revision,data FROM items WHERE email=? AND id=? AND deleted=0',
    email,
    id
  )
  if (!row) problem(404, 'Cette séance ne figure plus dans votre agenda.')
  const item: PlannerItem = {
    id,
    revision: row.revision,
    deleted: false,
    data: JSON.parse(row.data)
  }
  if (item.data.kind !== 'lesson') problem(400, 'Seul un cours possède un cahier de textes.')
  return item
}
async function linksFor(db: Database, email: string, id: string) {
  return db.rows<Link>('SELECT * FROM journal_links WHERE email=? AND item_id=? ORDER BY field', email, id)
}
async function versionOf(links: Link[]) {
  return digest(JSON.stringify(links.map(l => [l.field, l.observed, l.conflict, l.assignments || null, l.native_observed || null])))
}
/** Collect unresolved local and provider snapshots grouped by lesson. */
export async function journalConflicts(db: Database, email: string) {
  const links = await db.rows<Link & { data: string, revision: number }>(
    `SELECT l.*, i.data, i.revision FROM journal_links l
    JOIN items i ON i.email=l.email AND i.id=l.item_id
    WHERE l.email=? AND i.deleted=0 AND EXISTS(
      SELECT 1 FROM journal_links c WHERE c.email=l.email AND c.item_id=l.item_id AND c.conflict=1
    ) ORDER BY l.item_id,l.field`,
    email
  )
  const grouped = new Map<string, typeof links>()
  for (const row of links) {
    const group = grouped.get(row.item_id)
    if (group) group.push(row)
    else grouped.set(row.item_id, [row])
  }
  const result: JournalConflict[] = []
  for (const [id, rows] of grouped) {
    const item = { data: JSON.parse(rows[0]!.data), revision: rows[0]!.revision }
    const local = journalText(item.data),
      remote = { ...local }
    for (const row of rows) if (row.conflict) {
      remote[row.field] = row.native_observed ? nativeSummary(row.field, JSON.parse(row.native_observed)) : row.observed
      if (row.native_observed) local[row.field] = nativeSummary(row.field, localParts(item.data, row.field))
    }
    result.push({
      itemId: id,
      revision: item.revision,
      remoteVersion: await versionOf(rows),
      local,
      remote
    })
  }
  return result
}
/** Apply a conflict choice after checking the local revision and observed remote version. */
export async function resolveJournal(
  db: Database,
  email: string,
  input: {
    itemId: string
    revision: number
    remoteVersion: string
    choice: string
  }
) {
  const item = await journalItem(db, email, input.itemId)
  const rows = await linksFor(db, email, item.id)
  if (
    item.revision !== input.revision
    || !rows.some(l => l.conflict)
    || (await versionOf(rows)) !== input.remoteVersion
  )
    problem(409, 'Le conflit a changé. Comparez à nouveau les versions.')
  const fields = rows.filter(l => l.conflict)
  if (input.choice === 'remote') {
    const data = { ...item.data }
    for (const row of fields) {
      if (row.native_observed) {
        installParts(data, row.field, JSON.parse(row.native_observed))
        continue
      }
      data[row.field] = row.observed
      if (row.field === 'homework')
        data.assignments = row.assignments
          ? JSON.parse(row.assignments)
          : row.observed
            ? [{ text: row.observed }]
            : []
    }
    const issue = validateItem(data)
    if (issue) problem(422, issue)
    await storeItem(db, email, item.id, item.revision, false, data)
  }
  for (const row of fields)
    if (row.field === 'homework' && row.assignments) {
      const tasks: Assignment[] = JSON.parse(row.assignments)
      await db.run(
        'UPDATE journal_links SET assignment_base=? WHERE email=? AND item_id=? AND field=?',
        JSON.stringify(tasks.map(t => t.text)),
        email,
        item.id,
        row.field
      )
    }
  // A concurrent local edit stays pending against the last read provider text.
  await db.run(
    'UPDATE journal_links SET base=observed,native_base=native_observed,checked_revision=0,conflict=0 WHERE email=? AND item_id=? AND conflict=1',
    email,
    item.id
  )
}
/** Update pending journal state and report outstanding conflicts for this account. */
export async function syncJournal(db: Database, email: string) {
  await refreshNativePending(db, email)
  const [summary] = await db.rows<{ linked: number, pending: number, conflicts: number }>(
    `SELECT count(*) linked,
    count(distinct CASE WHEN l.conflict=0 AND CASE WHEN l.native_base IS NULL THEN coalesce(json_extract(i.data,'$.'||l.field),'')<>l.base ELSE l.native_pending END THEN l.item_id END) pending,
    count(distinct CASE WHEN l.conflict=1 THEN l.item_id END) conflicts
    FROM journal_links l JOIN items i ON i.email=l.email AND i.id=l.item_id WHERE l.email=? AND i.deleted=0`,
    email
  )
  return {
    status: summary?.linked ? 'ready' : 'disabled',
    provider: 'device',
    pulled: 0,
    pushed: 0,
    conflicts: summary?.conflicts || 0,
    pending: summary?.pending || 0
  }
}

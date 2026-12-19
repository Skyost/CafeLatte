import type { Assignment } from '../../shared/assignments'
import { validateItem, type ItemData, type PlannerItem } from '../../shared/planner'
import {
  journalText,
  type JournalComparison,
  type JournalConflict,
  type JournalField
} from '../../shared/journal'
import { journalDifferences } from '../pronote/journal-differences'
import type { Database, Val } from './platform-types'

interface Link {
  item_id: string
  field: JournalField
  base: string
  observed: string
  native_base?: string | null
  native_observed?: string | null
  native_pending: number
  assignment_base?: string | null
  assignments?: string | null
  conflict: number
}
/** Read an active lesson belonging to the account before a journal operation. */
export async function journalItem(db: Database, email: string, id: string) {
  const [row] = await db.rows<{ revision: number, data: string }>(
    'SELECT revision,data FROM items WHERE email=? AND id=? AND deleted=0',
    email,
    id
  )
  if (!row) {
    problem(404, 'Cette séance ne figure plus dans votre agenda.')
  }
  const item: PlannerItem = {
    id,
    revision: row.revision,
    deleted: false,
    data: JSON.parse(row.data)
  }
  if (item.data.kind !== 'lesson') {
    problem(400, 'Seul un cours possède un cahier de textes.')
  }
  return item
}
/** Older imports can have a structured common version but no separate observation. */
const observedParts = (row: Link) => row.native_observed ?? row.native_base

async function versionOf(links: Link[]) {
  return digest(JSON.stringify(links.map(l => [l.field, l.base, l.observed, l.conflict, l.native_pending, l.assignments, observedParts(l)])))
}
// Shared by the agenda count and the detailed, on-demand comparison.
const pendingSection = `l.conflict=0 AND CASE WHEN l.native_base IS NULL
  THEN coalesce(json_extract(i.data,'$.'||l.field),'')<>l.base ELSE l.native_pending END`

/** Restoration must select exactly the sections included in the comparison. */
function comparisonRows(db: Database, email: string, itemId: string) {
  return db.rows<Link & { data: string, revision: number, pending: number }>(
    `SELECT l.*,i.data,i.revision,(${pendingSection}) pending FROM journal_links l
     JOIN items i ON i.email=l.email AND i.id=l.item_id
     WHERE l.email=? AND l.item_id=? AND i.deleted=0 ORDER BY l.field`, email, itemId
  )
}

/** Compare only one lesson against its last provider observation, without contacting PRONOTE. */
export async function journalComparison(db: Database, email: string, itemId: string): Promise<JournalComparison> {
  const rows = await comparisonRows(db, email, itemId)
  const first = rows[0]
  if (!first) {
    problem(404, 'Cette séance ne figure plus dans le cahier.')
  }
  const data = JSON.parse(first.data)
  return {
    itemId,
    revision: first.revision,
    remoteVersion: await versionOf(rows),
    sections: rows.filter(row => row.conflict || row.pending).map((row) => {
      const observed = observedParts(row)
      const local = journalText(data)[row.field]
      return {
        field: row.field,
        conflict: Boolean(row.conflict),
        differences: observed
          ? journalDifferences(row.field, localParts(data, row.field), JSON.parse(observed))
          : local === row.observed ? [] : [{ label: row.field === 'content' ? 'Texte' : 'Consigne', local, remote: row.observed }]
      }
    })
  }
}
/** Include both sections in the version, even if only one of them is disputed. */
async function conflictSnapshot(db: Database, email: string) {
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
    if (group) {
      group.push(row)
    }
    else {
      grouped.set(row.item_id, [row])
    }
  }
  const lessons = await Promise.all(Array.from(grouped, async ([itemId, rows]) => ({
    itemId, rows, revision: rows[0]!.revision, remoteVersion: await versionOf(rows)
  })))
  // The SQL order is stable. A new conflict, an edit or a resolution invalidates the whole choice.
  const version = await digest(JSON.stringify([email, lessons.map(l => [l.itemId, l.revision, l.remoteVersion])]))
  return { lessons, version }
}

/** Collect unresolved local and provider snapshots grouped by lesson. */
export async function journalConflicts(db: Database, email: string) {
  const { lessons, version } = await conflictSnapshot(db, email)
  const conflicts: JournalConflict[] = lessons.map(({ itemId, rows, revision, remoteVersion }) => {
    const data: ItemData = JSON.parse(rows[0]!.data)
    const local = journalText(data),
      remote = { ...local }
    for (const row of rows) {
      if (row.conflict) {
        remote[row.field] = row.native_observed ? nativeSummary(row.field, JSON.parse(row.native_observed)) : row.observed
        if (row.native_observed) {
          local[row.field] = nativeSummary(row.field, localParts(data, row.field))
        }
      }
    }
    return { itemId, revision, remoteVersion, local, remote }
  })
  return { conflicts, version }
}

/** Replace only the selected sections, retaining private notes and independent drafts. */
function restoreSections(original: ItemData, fields: Link[]) {
  const data = { ...original }
  for (const row of fields) {
    const observed = observedParts(row)
    if (observed) {
      installParts(data, row.field, JSON.parse(observed))
      continue
    }
    data[row.field] = row.observed
    if (row.field === 'homework') {
      data.assignments = row.assignments
        ? JSON.parse(row.assignments)
        : row.observed
          ? [{ text: row.observed }]
          : []
    }
  }
  const issue = validateItem(data)
  if (issue) {
    problem(422, issue)
  }
  return data
}
/** Resolve only conflicts, or explicitly restore every displayed section of one lesson. */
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
  const rows = await comparisonRows(db, email, item.id)
  const restore = input.choice === 'restore'
  const fields = rows.filter(row => row.conflict || (restore && row.pending))
  if (
    item.revision !== input.revision
    || !fields.length
    || (await versionOf(rows)) !== input.remoteVersion
  ) {
    problem(409, 'La séance a changé. Comparez à nouveau les versions.')
  }
  if (restore || input.choice === 'remote') {
    await storeItem(db, email, item.id, item.revision, false, restoreSections(item.data, fields))
  }
  await db.batch(resolutionStatements(email, item.id, fields))
}

/** Advance the common baseline without sending anything to the teacher service. */
function resolutionStatements(email: string, id: string, fields: Link[]) {
  const statements: { sql: string, args: Val[] }[] = []
  for (const row of fields) {
    if (row.field === 'homework' && row.assignments) {
      const tasks: Assignment[] = JSON.parse(row.assignments)
      statements.push({
        sql: 'UPDATE journal_links SET assignment_base=? WHERE email=? AND item_id=? AND field=?',
        args: [JSON.stringify(tasks.map(t => t.text)), email, id, row.field]
      })
    }
  }
  // A concurrent local edit stays pending against the last read provider text.
  statements.push({
    sql: `UPDATE journal_links SET base=observed,native_base=coalesce(native_observed,native_base),checked_revision=0,native_pending=0,conflict=0
     WHERE email=? AND item_id=? AND field IN (${fields.map(() => '?').join(',')})`,
    args: [email, id, ...fields.map(row => row.field)]
  })
  return statements
}

/**
 * Resolve a confirmed list under the journal lock. Ordinary agenda edits do not
 * take that lock, so check their revisions again inside the atomic SQLite/D1 batch.
 */
export async function resolveAllJournals(db: Database, email: string, expected: string, choice: 'local' | 'remote') {
  const { lessons, version } = await conflictSnapshot(db, email)
  const stale = 'La liste des séances a changé. Vérifiez les versions avant de réessayer.'
  if (expected !== version || lessons.length < 2) {
    problem(409, stale)
  }
  const statements: { sql: string, args: Val[] }[] = [{
    sql: `INSERT INTO notebook_write_guard SELECT 1 FROM json_each(?) j
      WHERE NOT EXISTS (SELECT 1 FROM items i WHERE i.email=? AND i.id=json_extract(j.value,'$[0]')
        AND i.deleted=0 AND i.revision=json_extract(j.value,'$[1]')) LIMIT 1`,
    args: [JSON.stringify(lessons.map(l => [l.itemId, l.revision])), email]
  }]
  const updates: Pick<PlannerItem, 'id' | 'data'>[] = []
  for (const { itemId, rows } of lessons) {
    const fields = rows.filter(row => row.conflict)
    if (choice === 'remote') {
      updates.push({ id: itemId, data: restoreSections(JSON.parse(rows[0]!.data), fields) })
    }
    statements.push(...resolutionStatements(email, itemId, fields))
  }
  await classifyAbsentLessons(db, email, updates.filter(({ data }) => data.fromFeed && data.sourceStatus === 'absent'))
  for (const { id, data } of updates) {
    statements.push({ sql: 'UPDATE items SET data=?,revision=revision+1 WHERE email=? AND id=?', args: [JSON.stringify(data), email, id] })
  }
  try {
    await db.batch(statements)
  }
  catch (error) {
    if ((await conflictSnapshot(db, email)).version !== expected) {
      problem(409, stale)
    }
    throw error
  }
  return { resolved: lessons.length }
}
/** Update pending journal state and report outstanding conflicts for this account. */
export async function syncJournal(db: Database, email: string) {
  await refreshNativePending(db, email)
  const [summary] = await db.rows<{ linked: number, pending_ids: string, conflicts: number }>(
    `SELECT count(*) linked,
    json_group_array(DISTINCT l.item_id) FILTER (WHERE ${pendingSection}) pending_ids,
    count(distinct CASE WHEN l.conflict=1 THEN l.item_id END) conflicts
    FROM journal_links l JOIN items i ON i.email=l.email AND i.id=l.item_id WHERE l.email=? AND i.deleted=0`,
    email
  )
  const pendingItems: string[] = JSON.parse(summary?.pending_ids || '[]')
  return {
    status: summary?.linked ? 'ready' : 'disabled',
    provider: 'device',
    pulled: 0,
    pushed: 0,
    conflicts: summary?.conflicts || 0,
    pending: pendingItems.length,
    pendingItems
  }
}

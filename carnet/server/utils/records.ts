import type { Database } from './platform-types'
import type { ItemData, PlannerItem } from '../../shared/planner'

interface Row {
  id: string
  revision: number
  deleted: number
  data: string
}
const columns = 'id,revision,deleted,data'
function unpack(row: Row): PlannerItem {
  return {
    id: row.id,
    revision: row.revision,
    deleted: Boolean(row.deleted),
    data: JSON.parse(row.data)
  }
}
/** Read all items, including tombstones, for one account. */
export async function listItems(db: Database, email: string) {
  return (await db.rows<Row>('SELECT ' + columns + ' FROM items WHERE email=? ORDER BY id', email)).map(
    unpack
  )
}
/**
 * Read one account’s sync feed after an exclusive change cursor. Item revisions
 * belong to individual records. The cursor orders changes across the notebook.
 *
 * @returns Up to 100 current records including tombstones. Continue with
 * `cursor` while `more` is true. If the supplied cursor exceeds the latest
 * sequence, `reset` is true and the page starts from the beginning.
 */
export async function changedItems(db: Database, email: string, after: number) {
  const [last] = await db.rows<{ seq: number }>('SELECT coalesce(max(sequence),0) seq FROM item_changes WHERE email=?', email)
  const reset = after > last!.seq
  const rows = await db.rows<Row & { sequence: number }>(
    `SELECT i.id,i.revision,i.deleted,i.data,c.sequence FROM item_changes c JOIN items i USING(email,id)
     WHERE c.email=? AND c.sequence>? ORDER BY c.sequence LIMIT 101`, email, reset ? 0 : after)
  const page = rows.slice(0, 100)
  return {
    items: page.map(unpack),
    cursor: page.at(-1)?.sequence ?? (reset ? 0 : after),
    more: rows.length > page.length,
    reset
  }
}

/**
 * Create at base revision zero or update the exact revision previously read.
 * A retry of an identical next revision returns the committed record. Annual
 * cleanup tombstones accept a repeated deletion and prevent resurrection.
 *
 * @throws HTTP 409 when a competing write prevents this revision from being saved.
 */
export async function storeItem(
  db: Database,
  email: string,
  id: string,
  base: number,
  deleted: boolean,
  data: ItemData
): Promise<PlannerItem> {
  // The teacher can still open a missing lesson via “show hidden” and prepare it.
  if (!deleted && data.fromFeed && data.sourceStatus === 'absent') {
    await classifyAbsentLessons(db, email, [{ id, data }])
  }
  const json = JSON.stringify(data)
  const flag = Number(deleted)
  const changed
    = base === 0
      ? await db.rows<Row>(
          'INSERT INTO items(email,id,revision,deleted,data) VALUES(?,?,1,?,?) ON CONFLICT DO NOTHING RETURNING '
          + columns,
          email,
          id,
          flag,
          json
        )
      : await db.rows<Row>(
          'UPDATE items SET revision=revision+1,deleted=?,data=? WHERE email=? AND id=? AND revision=?'
          + ` AND NOT (deleted=1 AND json_extract(data,'$.annualReset') IS 1) RETURNING `
          + columns,
          flag,
          json,
          email,
          id,
          base
        )
  if (changed[0]) {
    return unpack(changed[0])
  }
  const [current] = await db.rows<Row>('SELECT ' + columns + ' FROM items WHERE email=? AND id=?', email, id)
  if (current && current.revision === base + 1 && current.data === json && current.deleted === flag) {
    return unpack(current)
  }
  if (current?.deleted && JSON.parse(current.data).annualReset === true) {
    if (deleted) {
      return unpack(current)
    }
    problem(409, 'Cette fiche a été effacée lors du changement d’année scolaire.')
  }
  problem(409, 'Cette fiche a changé sur un autre appareil. Actualisez avant de reprendre la modification.')
}

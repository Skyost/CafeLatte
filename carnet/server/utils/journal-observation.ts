import { assignmentsOf, homeworkText, type Assignment } from '../../shared/assignments.ts'
import { blocksOf, setBlocks, blocksSummary, workSummary, type JournalBlock } from '../../shared/journal-blocks.ts'
import { lessonCategoryKey } from '../../shared/lesson-categories.ts'
import { documentText } from '../../shared/lesson-document.ts'
import { calendarJournal } from '../../shared/pronote-calendar.ts'
import { validateItem, type ItemData } from '../../shared/planner.ts'
import type { JournalField } from '../../shared/journal.ts'
import type { Database } from './platform-types.ts'
import { sameSection, type Section } from '../pronote/journal-parts.ts'

type Parts = JournalBlock[] | Assignment[]
/** Build the human-readable version of a native journal section. */
export const nativeSummary = (field: JournalField, parts: Parts) =>
  field === 'content' ? blocksSummary(parts as JournalBlock[]) : workSummary(parts as Assignment[])
/** Read either structured content blocks or assignments from the local item. */
export const localParts = (data: ItemData, field: JournalField) =>
  field === 'content' ? blocksOf(data) : assignmentsOf(data)
/** Apply one structured section and update its plain-text counterpart. */
export function installParts(data: ItemData, field: JournalField, parts: Parts) {
  if (field === 'content') setBlocks(data, parts as JournalBlock[])
  else {
    data.assignments = parts as Assignment[]
    data.homework = homeworkText(data.assignments)
  }
}
function identified(parts: Parts, reference: Parts): Parts {
  if (parts.some(p => p.id) || parts.length !== reference.length) return parts
  if (parts.length === 1) return [{ ...parts[0]!, id: reference[0]?.id }] as Parts
  return parts.map((part) => {
    const matches = reference.filter(other =>
      'text' in part && 'text' in other
        ? part.text === other.text
        : 'ops' in part
          && 'ops' in other
          && part.title === other.title
          && documentText(part.ops) === documentText(other.ops)
    )
    return matches.length === 1 ? { ...part, id: matches[0]!.id } : part
  }) as Parts
}

// A previously imported calendar uses a single rich document even for several native blocks.
function legacyImport(data: ItemData, field: JournalField) {
  const journal = calendarJournal(String((data.sourceSnapshot as ItemData | undefined)?.sourceDescription || ''))
  if (!journal) return
  return localParts(
    {
      kind: 'lesson',
      title: '',
      lessonTitle: journal.lessonTitle,
      content: journal.content,
      contentOps: journal.ops,
      attachments: journal.attachments,
      assignments: journal.assignments
    },
    field
  )
}

type NativeLink = { native_base: string | null, base: string }

/** Compare the local, last common and new remote sections to choose a pull, write or conflict. */
export function reconcileNativeParts(
  item: ItemData,
  field: JournalField,
  remote: Parts,
  link?: NativeLink,
  alreadyPublished = false,
  adoptPublication = false
) {
  const data = { ...item }
  let local = localParts(item, field)
  let base: Parts
  if (link?.native_base) base = JSON.parse(link.native_base)
  else {
    const calendar = legacyImport(item, field)
    // Before the first provider read, the draft may have a type but no block ID yet.
    if (field === 'content' && item.plannedCategory && !item.contentId && local.length === 1 && remote.length) {
      const untyped = [{ ...local[0] as JournalBlock, plannedCategory: undefined }]
      const target = remote.length === 1 && remote[0]?.id ? lessonCategoryKey(remote[0].id) : undefined
      if (target || (calendar && sameSection(field, untyped, calendar))) {
        // A combined calendar body needs an explicit target when the native journal has several blocks.
        data.categoryDrafts = { ...data.categoryDrafts, [target || 'single']: item.plannedCategory }
        local = untyped
      }
    }
    // Adopt identities only when the old single-document representation is unambiguous.
    if (calendar && sameSection(field, local, calendar)) local = remote
    else if (field === 'homework' || remote.length <= 1) local = identified(local, remote)
    base = calendar ? identified(calendar, remote) : []
    if (
      !calendar
      && link
      && link.base
      === (field === 'content'
        ? remote.map(b => documentText((b as JournalBlock).ops)).join('\n\n')
        : homeworkText(remote as Assignment[]))
    )
      base = remote
  }
  if (alreadyPublished) base = remote
  const equal = sameSection(field, local, remote)
  const pull = adoptPublication || equal || sameSection(field, local, base)
  const conflict = !pull && !sameSection(field, remote, base)
  installParts(data, field, pull ? remote : local)
  const common = pull ? remote : base
  const state = pull ? (equal ? 'equal' : 'pulled') : conflict ? 'conflict' : 'write'
  return {
    data,
    common,
    conflict,
    state
  }
}

/** Persist the result of a provider read along with the common base and pending state. */
export async function observeNativeParts(
  db: Database,
  email: string,
  id: string,
  field: JournalField,
  parts: Section,
  confirmedRevision?: number
) {
  const item = await journalItem(db, email, id),
    remote = parts[field]
  const [link] = await db.rows<NativeLink>(
    'SELECT native_base,base FROM journal_links WHERE email=? AND item_id=? AND field=?',
    email,
    id,
    field
  )
  const { data, common, conflict, state } = reconcileNativeParts(
    item.data,
    field,
    remote,
    link,
    confirmedRevision !== undefined,
    confirmedRevision === item.revision
  )
  const issue = validateItem(data)
  if (issue) problem(422, issue)
  const stored
    = JSON.stringify(data) === JSON.stringify(item.data)
      ? item
      : await storeItem(db, email, id, item.revision, false, data)
  const plain = (parts: Parts) =>
    field === 'homework'
      ? homeworkText(parts as Assignment[])
      : (parts as JournalBlock[]).map(b => documentText(b.ops)).join('\n\n')
  await db.run(
    `INSERT INTO journal_links(email,item_id,field,base,observed,conflict,native_base,native_observed,checked_revision,native_pending)
    VALUES(?,?,?,?,?,?,?,?,?,?) ON CONFLICT(email,item_id,field) DO UPDATE SET base=excluded.base, observed=excluded.observed,
    conflict=excluded.conflict,native_base=excluded.native_base,native_observed=excluded.native_observed,
    checked_revision=excluded.checked_revision,native_pending=excluded.native_pending`,
    email,
    id,
    field,
    plain(common),
    plain(remote),
    Number(conflict),
    JSON.stringify(common),
    JSON.stringify(remote),
    stored.revision,
    Number(state === 'write')
  )
  return {
    state,
    value: nativeSummary(field, localParts(data, field))
  }
}

/** Recheck edited sections. An edit that already matches the last PRONOTE observation resolves that section. */
export async function refreshNativePending(db: Database, email: string) {
  const changed = await db.rows<{
    item_id: string
    field: JournalField
    native_base: string
    native_observed: string | null
    conflict: number
    revision: number
    data: string
  }>(
    `SELECT l.item_id,l.field,l.native_base,l.native_observed,l.conflict,i.revision,i.data FROM journal_links l JOIN items i ON i.id=l.item_id AND i.email=l.email
     WHERE l.email=? AND i.deleted=0 AND l.native_base IS NOT NULL AND i.revision<>l.checked_revision`,
    email
  )
  for (let index = 0; index < changed.length; index += 50) {
    await db.batch(
      changed.slice(index, index + 50).map((row) => {
        const local = localParts(JSON.parse(row.data), row.field)
        const converged = row.conflict && row.native_observed && sameSection(row.field, local, JSON.parse(row.native_observed))
        const pending = !row.conflict && !sameSection(row.field, local, JSON.parse(row.native_base))
        return {
          sql: `UPDATE journal_links SET checked_revision=?,native_pending=?${converged ? ',base=observed,native_base=native_observed,conflict=0' : ''}
            WHERE email=? AND item_id=? AND field=? AND native_base=? AND native_observed IS ? AND checked_revision<? AND conflict=?
            AND EXISTS (SELECT 1 FROM items WHERE email=journal_links.email AND id=journal_links.item_id AND revision=?)`,
          args: [row.revision, Number(pending), email, row.item_id, row.field, row.native_base, row.native_observed, row.revision, row.conflict, row.revision]
        }
      })
    )
  }
}

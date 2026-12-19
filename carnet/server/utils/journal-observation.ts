import { assignmentsOf, homeworkText, type Assignment } from '../../shared/assignments.ts'
import { blocksOf, setBlocks, blocksSummary, workSummary, type JournalBlock } from '../../shared/journal-blocks.ts'
import { lessonCategoryKey } from '../../shared/lesson-categories.ts'
import { documentText } from '../../shared/lesson-document.ts'
import { importedCalendarJournal } from '../../shared/pronote-calendar.ts'
import { validateItem, type ItemData, type PlannerItem } from '../../shared/planner.ts'
import { journalFields, type JournalField } from '../../shared/journal.ts'
import type { Database, Val } from './platform-types.ts'
import type { DeviceJournalPage } from '../pronote/device-journal.ts'
import { normalizedSection, sameFile, sameSection, type Section } from '../pronote/journal-parts.ts'

type Parts = JournalBlock[] | Assignment[]
/** Build the human-readable version of a native journal section. */
export const nativeSummary = (field: JournalField, parts: Parts) =>
  field === 'content' ? blocksSummary(parts as JournalBlock[]) : workSummary(parts as Assignment[])
/** Read either structured content blocks or assignments from the local item. */
export const localParts = (data: ItemData, field: JournalField) =>
  field === 'content' ? blocksOf(data) : assignmentsOf(data)
/** Apply one structured section and update its plain-text counterpart. */
export function installParts(data: ItemData, field: JournalField, parts: Parts) {
  if (field === 'content') {
    setBlocks(data, parts as JournalBlock[])
  }
  else {
    data.assignments = parts as Assignment[]
    data.homework = homeworkText(data.assignments)
  }
}
function identified(parts: Parts, reference: Parts): Parts {
  if (parts.some(p => p.id) || parts.length !== reference.length) {
    return parts
  }
  if (parts.length === 1) {
    return [{ ...parts[0]!, id: reference[0]?.id }] as Parts
  }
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

/** Match renewed provider IDs only when every value and position agrees and each changed block is unambiguous. */
function withRenewedReferences(data: ItemData, field: JournalField, previous: Parts, remote: Parts, draft: Parts = previous) {
  if (previous.length !== remote.length || !previous.length) {
    return
  }
  if (!previous.some((part, i) => part.id !== remote[i]!.id)
    && !(previous.length === 1 && draft.length === 1 && draft[0]?.id && draft[0].id !== previous[0]!.id)) {
    return
  }
  const oldIds = new Set(previous.map(part => part.id)), newIds = new Set(remote.map(part => part.id))
  if (oldIds.has(undefined) || newIds.has(undefined) || oldIds.has('') || newIds.has('')
    || oldIds.size !== previous.length || newIds.size !== remote.length) {
    return
  }

  const values = normalizedSection(field, previous, false).map(value => JSON.stringify(value))
  const observed = normalizedSection(field, remote, false)
  const replacements = new Map<string, string>()
  for (const [i, part] of previous.entries()) {
    if (values[i] !== JSON.stringify(observed[i])) {
      return
    }
    const before = part.id!, after = remote[i]!.id!
    if (before === after) {
      continue
    }
    if (newIds.has(before) || oldIds.has(after) || values.indexOf(values[i]!) !== values.lastIndexOf(values[i]!)) {
      return
    }
    replacements.set(before, after)
  }
  // After an explicit “keep mine”, the draft can still point to an even older
  // ID. Only a single existing block has a unique target without its old key.
  if (previous.length === 1 && draft.length === 1 && draft[0]?.id && draft[0].id !== remote[0]!.id) {
    replacements.set(draft[0].id, remote[0]!.id!)
  }
  if (!replacements.size) {
    return
  }
  const parts = draft.map(part => part.id && replacements.has(part.id)
    ? { ...part, id: replacements.get(part.id) }
    : part) as Parts
  const retained = parts.flatMap(part => part.id ? [part.id] : [])
  if (new Set(retained).size !== retained.length || retained.some(id => !newIds.has(id))) {
    return
  }
  const updated = { ...data }
  if (field === 'content' && (data.lessonCategories?.length || data.categoryDrafts)) {
    const keys = new Map(Array.from(replacements, ([before, after]) => [lessonCategoryKey(before), lessonCategoryKey(after)]))
    const ids = new Set([...oldIds, ...newIds, ...replacements.keys()])
    if (new Set(Array.from(ids, id => lessonCategoryKey(id!))).size !== ids.size) {
      return
    }
    const drafts = new Map(Object.entries(data.categoryDrafts ?? {}))
    for (const [before, after] of keys) {
      const draft = drafts.get(before)
      if (!draft) {
        continue
      }
      if (drafts.has(after) && drafts.get(after) !== draft) {
        return
      }
      drafts.set(after, draft)
      drafts.delete(before)
    }
    const categories = data.lessonCategories?.map(block => ({ ...block, key: keys.get(block.key) ?? block.key }))
    if (categories && new Set(categories.map(block => block.key)).size !== categories.length) {
      return
    }
    if (categories) {
      updated.lessonCategories = categories
    }
    if (data.categoryDrafts) {
      updated.categoryDrafts = Object.fromEntries(drafts)
    }
  }
  installParts(updated, field, parts)
  if (!validateItem(updated)) {
    return updated
  }
}

/**
 * An unchanged attachment can acquire a new catalogue ID between teacher reads.
 * Follow the reference on the same block only when the draft still uses the
 * common version, the old ID has disappeared and the new entry has no namesake.
 * A deliberate local replacement must still reach the ordinary comparison.
 */
function renewDocumentReferences(local: Parts, base: Parts, remote: Parts,
  library: NonNullable<DeviceJournalPage['library']>) {
  if (local.length !== base.length || base.length !== remote.length
    || !base.some(part => part.attachments?.some(file => file.libraryId))) {
    return
  }
  const updated = [...local]
  const reference = [...base]
  let changed = false
  for (const [i, original] of base.entries()) {
    const draft = local[i]!, current = remote[i]!
    if (!original.id || draft.id !== original.id || !current.id) {
      return
    }
    const files = original.attachments
    if (!files?.length || files.length !== current.attachments?.length || files.length !== draft.attachments?.length) {
      continue
    }
    for (const [j, file] of files.entries()) {
      const saved = draft.attachments[j]!, observed = current.attachments[j]!
      if (!file.libraryId || !observed.libraryId || file.libraryId === observed.libraryId
        || saved.libraryId !== file.libraryId || !sameFile(saved, file) || !sameFile(observed, file)
        || library.some(row => row.N === file.libraryId)) {
        continue
      }
      const matches = library.filter(row => row.L === observed.label)
      if (matches.length !== 1 || matches[0]!.N !== observed.libraryId) {
        continue
      }
      updated[i] = { ...draft, attachments: updated[i]!.attachments!.with(j, observed) }
      reference[i] = { ...original, attachments: reference[i]!.attachments!.with(j, observed) }
      changed = true
    }
  }
  if (!changed) {
    return
  }
  return { local: updated as Parts, base: reference as Parts }
}

// A previously imported calendar uses a single rich document even for several native blocks.
function legacyImport(journal: ReturnType<typeof importedCalendarJournal>, field: JournalField) {
  if (!journal) {
    return
  }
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

/**
 * Older calendar refreshes could drop both the source description and its files
 * while retaining the imported text. Only fill an empty attachment list when the
 * entire section matches the native one without its IDs and documents. An older
 * common section would instead make a missing document a possible local removal.
 */
function completeCalendarImport(data: ItemData, field: JournalField, local: Parts, remote: Parts) {
  const source = data.sourceSnapshot as ItemData | undefined
  if (data.kind !== 'lesson' || !data.fromFeed || !data.schoolId || !source || source.lastJournal || data.sourceCalendarKind === 'excluded'
    || source.sourceAttachments?.length || /<strong\b/i.test(String(source.sourceDescription || ''))
    || data.nativeJournalBlank || data.sourceStatus === 'absent' || data.sourceStatus === 'cancelled'
    || !data.contentOps || documentText(data.contentOps) !== data.content || !data.attachments || !data.assignments
    || !remote.some(part => part.attachments?.length) || local.some(part => part.attachments?.length)
    || local.length !== remote.length) {
    return
  }
  if (field === 'content') {
    if (local.length !== 1 || !data.content || data.plannedCategory || Object.keys(data.categoryDrafts ?? {}).length) {
      return
    }
  }
  else if (homeworkText(data.assignments) !== data.homework || data.assignments.some(task => !task.text || !task.due)) {
    return
  }
  // A repeated assignment or a moved identifier makes document ownership ambiguous.
  const ids = new Set(remote.map(part => part.id))
  const projected = remote.map(part => ({ ...part, attachments: [] })) as Parts
  const values = normalizedSection(field, projected, false).map(value => JSON.stringify(value))
  if (ids.size !== remote.length || ids.has(undefined) || ids.has('')
    || local.some((part, i) => part.id && ids.has(part.id) && part.id !== remote[i]!.id)
    || new Set(values).size !== values.length
    || normalizedSection(field, local, false).some((value, i) => JSON.stringify(value) !== values[i])) {
    return
  }
  const updated = { ...data }
  installParts(updated, field, remote)
  if (!validateItem(updated)) {
    return updated
  }
}

interface AbsenceLink {
  item_id: string
  field: JournalField
  native_base: string | null
  conflict: number
}

/**
 * Mark only untouched imports as hidden. Read common versions together for the
 * missing occurrences, including local deletions whose current content is empty.
 * A lesson opened but never edited may have a native journal and provider files.
 * Its last calendar description is only a fallback for sections without a link.
 */
export async function classifyAbsentLessons(db: Database, email: string, missing: Pick<PlannerItem, 'id' | 'data'>[]) {
  const candidates = missing.filter(({ data }) => {
    if (data.kind !== 'lesson') {
      return false
    }
    data.hiddenByAbsence = false
    // Older clients sometimes saved only one of the two text representations.
    // In doubt, leave the lesson visible until the teacher reviews it.
    if ((data.assignments && data.homework !== undefined && homeworkText(data.assignments) !== data.homework)
      || (data.contentOps && data.content !== undefined && documentText(data.contentOps) !== data.content)) {
      return false
    }
    return !data.todos?.length && data.reminderMinutes == null && !data.courseId && !data.publicationDate
      && !data.publicationMode && !data.plannedCategory && !Object.keys(data.categoryDrafts ?? {}).length
  })
  if (!candidates.length) {
    return
  }
  const links = await db.rows<AbsenceLink>(
    `SELECT item_id,field,native_base,conflict FROM journal_links
     WHERE email=? AND item_id IN (SELECT value FROM json_each(?))`,
    email, JSON.stringify(candidates.map(row => row.id))
  )
  const bySection = new Map(links.map(link => [link.item_id + ':' + link.field, link]))
  for (const { id, data } of candidates) {
    const calendar = bySection.has(id + ':content') && bySection.has(id + ':homework') ? undefined : importedCalendarJournal(data)
    data.hiddenByAbsence = journalFields.every((field) => {
      const link = bySection.get(id + ':' + field)
      if (link) {
        // A plain-text legacy baseline cannot prove that the formatting and files are unchanged.
        return !link.conflict && !!link.native_base && sameSection(field, localParts(data, field), JSON.parse(link.native_base))
      }
      const source = data.sourceSnapshot as ItemData | undefined
      const imported = legacyImport(calendar, field) ?? (field === 'content' && source?.sourceAttachments?.length
        ? blocksOf({ attachments: source.sourceAttachments })
        : [])
      return sameSection(field, localParts(data, field), imported)
    })
  }
}

type NativeLink = { native_base: string | null, base: string }

interface ObservationOptions {
  /** Current teacher catalogue, available only on a detailed device read. */
  library?: DeviceJournalPage['library']
  /** The remote version was confirmed after sending a local edit. */
  alreadyPublished?: boolean
  /** Only replace the draft if no further edit arrived while publishing. */
  adoptPublication?: boolean
}

/** Compare the local, last common and new remote sections to choose a pull, write or conflict. */
export function reconcileNativeParts(
  item: ItemData,
  field: JournalField,
  remote: Parts,
  link?: NativeLink,
  { alreadyPublished, adoptPublication, library }: ObservationOptions = {}
) {
  let data = { ...item }
  if (field === 'content') {
    delete data.journalRefreshNeeded
  }
  let local = localParts(item, field)
  let base: Parts
  if (link?.native_base) {
    base = JSON.parse(link.native_base)
    if (library && !alreadyPublished) {
      const updated = renewDocumentReferences(local, base, remote, library)
      if (updated) {
        local = updated.local
        base = updated.base
      }
    }
  }
  else {
    const calendar = legacyImport(importedCalendarJournal(item), field)
    if (!link && !calendar && !alreadyPublished && !item.nativeJournalRead && !local.some(part => part.id)) {
      const completed = completeCalendarImport(data, field, local, remote)
      if (completed) {
        return { data: completed, common: remote, conflict: false, state: 'pulled' }
      }
    }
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
    if (calendar && sameSection(field, local, calendar)) {
      local = remote
    }
    else if (field === 'homework' || remote.length <= 1) {
      local = identified(local, remote)
    }
    base = calendar ? identified(calendar, remote) : []
    if (
      !calendar
      && link
      && link.base
      === (field === 'content'
        ? remote.map(b => documentText((b as JournalBlock).ops)).join('\n\n')
        : homeworkText(remote as Assignment[]))
    ) {
      base = remote
    }
  }
  // Compare PRONOTE with the last common version, not with the edited
  // draft. Only the provider references may move. Keep all local edits.
  if (link?.native_base && !alreadyPublished) {
    const rebound = withRenewedReferences(data, field, base, remote, local)
    if (rebound) {
      data = rebound
      local = localParts(data, field)
      base = remote
    }
  }
  if (alreadyPublished) {
    base = remote
  }
  const renewed = withRenewedReferences(data, field, local, remote)
  if (renewed) {
    return { data: renewed, common: remote, conflict: false, state: 'equal' }
  }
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
  options: { confirmedRevision?: number, library?: DeviceJournalPage['library'] } = {}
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
    {
      library: options.library,
      alreadyPublished: options.confirmedRevision !== undefined,
      adoptPublication: options.confirmedRevision === item.revision
    }
  )
  const issue = validateItem(data)
  if (issue) {
    problem(422, issue)
  }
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

interface StoredSection {
  item_id: string
  field: JournalField
  native_base: string
  native_observed: string | null
  conflict: number
  checked_revision: number
  revision: number
  data: string
}

/** Recheck a cached section without consulting the provider. Both writes use the same observation and item revision. */
function refreshStatements(email: string, row: StoredSection) {
  const data: ItemData = JSON.parse(row.data)
  const local = localParts(data, row.field)
  const observed: Parts | undefined = row.conflict && row.native_observed ? JSON.parse(row.native_observed) : undefined
  // Only retry conflicts flagged by the one-time calendar repair. An ordinary
  // edit against a known journal must never silently bring deleted files back.
  const repaired = observed && row.checked_revision === 0 && row.native_base === '[]' && data.nativeJournalRead
    && completeCalendarImport(data, row.field, local, observed)
  const renewed = repaired || (observed && withRenewedReferences(data, row.field, local, observed))
  const equal = renewed || (observed && sameSection(row.field, local, observed))
  const pending = !row.conflict && !sameSection(row.field, local, JSON.parse(row.native_base))
  const revision = renewed ? row.revision + 1 : row.revision
  const link = 'email=? AND item_id=? AND field=? AND native_base=? AND native_observed IS ? AND checked_revision=? AND conflict=?'
  const args = [email, row.item_id, row.field, row.native_base, row.native_observed, row.checked_revision, row.conflict]
  const writes: { sql: string, args: Val[] }[] = []
  const updated = renewed && JSON.stringify(renewed)
  if (updated) {
    writes.push({
      sql: `UPDATE items SET data=?,revision=revision+1 WHERE email=? AND id=? AND revision=? AND deleted=0
        AND EXISTS (SELECT 1 FROM journal_links WHERE ${link})`,
      args: [updated, email, row.item_id, row.revision, ...args]
    })
  }
  writes.push({
    sql: `UPDATE journal_links SET checked_revision=?,native_pending=?${equal ? ',base=observed,native_base=native_observed,conflict=0' : ''}
      WHERE ${link} AND EXISTS (SELECT 1 FROM items WHERE email=journal_links.email AND id=journal_links.item_id
      AND deleted=0 AND revision=?${updated ? ' AND data=?' : ''})`,
    args: [revision, Number(pending), ...args, revision, ...(updated ? [updated] : [])]
  })
  return writes
}

/** Process the sections in sequence so a renewed content reference cannot invalidate a homework update on the same item. */
export async function refreshNativePending(db: Database, email: string) {
  for (const field of journalFields) {
    const changed = await db.rows<StoredSection>(
      `SELECT l.item_id,l.field,l.native_base,l.native_observed,l.conflict,l.checked_revision,i.revision,i.data FROM journal_links l JOIN items i ON i.id=l.item_id AND i.email=l.email
       WHERE l.email=? AND l.field=? AND i.deleted=0 AND l.native_base IS NOT NULL AND i.revision>l.checked_revision`,
      email, field
    )
    for (let index = 0; index < changed.length; index += 25) {
      await db.batch(changed.slice(index, index + 25).flatMap(row => refreshStatements(email, row)))
    }
  }
}

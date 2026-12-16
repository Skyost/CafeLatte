import { type LessonCategory, lessonCategoryKey, validCategoryBlocks } from './lesson-categories.ts'
import type { ItemData } from './planner.ts'

type ObjectMap = Record<string, unknown>
const object = (v: unknown): ObjectMap | undefined =>
  v && typeof v === 'object' && !Array.isArray(v) ? v as ObjectMap : undefined
const value = (v: unknown) => object(v)?.V

/** Includes the legacy status stored when a read returned no journal. */
export type JournalAccess = NonNullable<ItemData['journalAccess']>
/** Access and category metadata extracted from a teacher journal response. */
export interface NativeJournal {
  /** Known write capability, absent when the provider result is inconclusive. */
  access?: 'editable' | 'locked'
  /** The provider completed the lookup but returned no journal. */
  missing?: true
  /** Observed content types, absent if the result could not be decoded. */
  categories?: LessonCategory[]
}

/** Return whether the provider explicitly disallows a journal write. */
export function journalIsReadOnly(access: JournalAccess | undefined) {
  return access === 'locked'
}

/** Whether a saved lesson can be sent from a connected notebook. PRONOTE rechecks access at publication. */
export function canSendJournal(data: ItemData | undefined) {
  return data?.kind === 'lesson' && !!data.schoolId && !journalIsReadOnly(data.journalAccess)
    && data.sourceStatus !== 'absent' && data.sourceStatus !== 'cancelled'
}

/** An inconclusive read preserves established permissions and retires the old inferred lock. */
export function accessAfterRead(previous: JournalAccess | undefined, native: NativeJournal) {
  return native.access ?? (previous === 'unavailable' ? undefined : previous)
}

/** 'stale' means PRONOTE could not be read again, but the type from an earlier read is shown. */
export function categoryReadState(native: NativeJournal | undefined, access: JournalAccess | undefined, hasContent: boolean,
  rateLimited = false, known = false) {
  if (!native?.missing && access !== 'unavailable' && !journalIsReadOnly(access) && native?.categories === undefined && (access === 'editable' || hasContent || known)) {
    return known ? 'stale' : rateLimited ? 'rateLimited' : 'unknown'
  }
}

/** PRONOTE uses a zero reference or a missing value for a block with no assigned category. */
export function journalCategoryName(reference: unknown) {
  const category = object(value(reference))
  const unassigned = reference == null || category?.N === '0' || category?.N === 0
  return unassigned && (category?.L == null || category.L === '') ? 'Aucune' : category?.L
}

/** Extract metadata only when the provider response identifies the requested course. */
export function nativeJournal(response: unknown, courseId: string): NativeJournal {
  const data = object(response)
  const journals = value(data?.listeCahiersDeTexte)
  if (!Array.isArray(journals)) {
    return {}
  }
  if (!journals.length) {
    return data?.voirTousLeCDTetCharge === true ? { missing: true } : {}
  }
  const matches = journals.map(object).filter(j => object(value(j?.cours))?.N === courseId)
  if (matches.length !== 1) {
    return {}
  }
  const journal = matches[0]!
  const access = journal.verrouille === true ? 'locked' : journal.verrouille === false ? 'editable' : undefined
  const rows = value(journal.listeContenus)
  if (!Array.isArray(rows)) {
    return { access }
  }
  const categories: LessonCategory[] = []
  for (const r of rows) {
    const row = object(r), name = journalCategoryName(row?.categorie)
    if (typeof row?.N !== 'string' || !row.N || typeof name !== 'string') {
      return { access }
    }
    categories.push({
      key: lessonCategoryKey(row.N),
      title: typeof row.L === 'string' ? row.L : '',
      name
    })
  }
  return { access, categories: validCategoryBlocks(categories) ? categories : undefined }
}

/** Reconcile observed block identities and remove already applied local type changes. */
export function applyLessonCategories(data: ItemData, blocks: LessonCategory[]) {
  const previous = data.lessonCategories || []
  data.lessonCategories = blocks
  if (!data.categoryDrafts) {
    return
  }
  const drafts = new Map(Object.entries(data.categoryDrafts))
  for (const block of blocks) {
    if (blocks.filter(b => b.key === block.key).length !== 1) {
      continue
    }
    // The web editor and the mobile protocol identify content blocks differently.
    const old = previous.filter(b => b.title === block.title)
    if (old.length === 1 && blocks.filter(b => b.title === block.title).length === 1) {
      const key = old[0]!.key
      const draft = drafts.get(key)
      if (key !== block.key && draft && !drafts.get(block.key) && !blocks.some(b => b.key === key)) {
        drafts.set(block.key, draft)
        drafts.delete(key)
      }
    }
    if (drafts.get(block.key) === block.name) {
      drafts.delete(block.key)
    }
  }
  if (blocks.length === 1 && drafts.get('single') === blocks[0]?.name) {
    drafts.delete('single')
  }
  data.categoryDrafts = Object.fromEntries(drafts)
}

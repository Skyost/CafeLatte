import {
  documentFor,
  documentText,
  plainDocument,
  validAttachments,
  validDocument,
  type LessonAttachment,
  type TextOp
} from './lesson-document.ts'
import { validCategoryName } from './lesson-categories.ts'
import type { ItemData } from './planner.ts'
import type { Assignment } from './assignments.ts'

/** One independently titled and formatted entry in a lesson journal. */
export interface JournalBlock {
  /** Provider identifier retained across edits, absent for new blocks. */
  id?: string
  /** Type requested for a new block before PRONOTE assigns its identifier. */
  plannedCategory?: string
  /** Teacher-entered title of this block. */
  title: string
  /** Ordered rich-text operations representing the body. */
  ops: TextOp[]
  /** Files or links belonging specifically to this block. */
  attachments: LessonAttachment[]
}

/** Check the shape and size limits of a block before saving it. */
export function validBlock(block: JournalBlock) {
  return (
    block
    && (block.id === undefined || (typeof block.id === 'string' && block.id.length <= 300))
    && (block.plannedCategory === undefined || validCategoryName(block.plannedCategory))
    && typeof block.title === 'string'
    && block.title.length <= 1000
    && validDocument(block.ops)
    && validAttachments(block.attachments)
  )
}

/** Read primary and additional content as a single ordered list, dropping empty placeholders. */
export function blocksOf(data: Partial<ItemData>): JournalBlock[] {
  const first = {
    id: data.contentId,
    ...(data.plannedCategory && { plannedCategory: data.plannedCategory }),
    title: data.lessonTitle || '',
    ops: documentFor(data),
    attachments: data.attachments || []
  }
  return [first, ...(data.additionalContents || [])].filter(
    b => b.id || b.plannedCategory || b.title || documentText(b.ops) || b.attachments.length
  )
}

/** Build the plain-text lesson preview across all content blocks. */
export function lessonBody(data: Partial<ItemData>) {
  return [
    data.content,
    ...(data.additionalContents || []).map(b => [b.title, documentText(b.ops)].filter(Boolean).join('\n'))
  ]
    .filter(Boolean)
    .join('\n\n')
}

/** Whether a lesson has content of its own: a title, some text or a document, in any of its blocks. */
export function hasLessonContent(data: Partial<ItemData>) {
  return data.kind === 'lesson' && Boolean(
    data.lessonTitle?.trim()
    || lessonBody(data).trim()
    || data.attachments?.length
    || data.additionalContents?.some(block => block.attachments?.length)
  )
}

/** Replace the item's blocks and update the primary block's plain-text representation. */
export function setBlocks(data: ItemData, blocks: JournalBlock[]) {
  const first = blocks[0]
  data.plannedCategory = first?.plannedCategory
  data.contentId = first?.id
  data.lessonTitle = first?.title || ''
  data.contentOps = first?.ops || plainDocument('')
  data.content = documentText(data.contentOps)
  data.attachments = first?.attachments || []
  data.additionalContents = blocks.slice(1)
}

/** Normalize a French or ISO date to YYYY-MM-DD, rejecting impossible dates. */
export function assignmentDate(value?: string) {
  if (!value) {
    return undefined
  }
  const match = /^([0-9]{1,2})\/([0-9]{1,2})\/(\d{4})$/.exec(value)
  const iso = match ? [match[3], match[2]!.padStart(2, '0'), match[1]!.padStart(2, '0')].join('-') : value
  if (!/^\d{4}-\d{2}-\d{2}$/.test(iso)) {
    return undefined
  }
  const d = new Date(iso + 'T12:00:00Z')
  return Number.isFinite(+d) && d.toISOString().startsWith(iso) ? iso : undefined
}

const dueFormat = new Intl.DateTimeFormat('fr-FR', { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'UTC' })

/**
 * Display a homework deadline, such as « jeudi 3 décembre ».
 * The web editor stores YYYY-MM-DD while the mobile editor and PRONOTE store DD/MM/YYYY; free text is kept as is.
 */
export function assignmentDue(value?: string) {
  const iso = assignmentDate(value)
  return iso ? dueFormat.format(new Date(iso + 'T12:00:00Z')) : value?.trim() || undefined
}

/** Summarize lesson blocks and their attachment labels for comparison or display. */
export function blocksSummary(blocks: JournalBlock[]) {
  return blocks
    .map(b => [b.title, documentText(b.ops), ...b.attachments.map(a => a.label)].filter(Boolean).join('\n'))
    .join('\n\n')
}

/** Summarize homework instructions, deadlines and attachment labels. */
export function workSummary(work: Assignment[]) {
  return work
    .map(w => [w.text, w.due, ...(w.attachments || []).map(a => a.label)].filter(Boolean).join(' · '))
    .join('\n\n')
}

import { type Assignment, assignmentsOf, homeworkText } from '../../shared/assignments.ts'
import { assignmentDue, blocksOf, type JournalBlock, setBlocks } from '../../shared/journal-blocks.ts'
import { lessonCategoryKey } from '../../shared/lesson-categories.ts'
import { documentText, type LessonAttachment, plainDocument, validAttachments } from '../../shared/lesson-document.ts'
import type { ItemData } from '../../shared/planner.ts'

/** Replacement and sending are independent choices. A plain paste never requests publication. */
export type EventPasteAction = { replace: boolean, send: boolean }
/** Commands shared by the timetable menu and the open editor. */
export type EventClipboardAction = 'copy' | EventPasteAction

/**
 * Build an independent clipboard payload from a lesson or an event’s notes.
 * PRONOTE attachments keep their library ID, or take the one of an unambiguous matching resource.
 * Others stay by name when the saved source lesson can still serve them at paste time; `omitted`
 * signals the ones dropped because it cannot.
 *
 * @param attached - Known provider resources to match by name when the source has no library ID.
 * @param sourceItem - Saved lesson that owns the PRONOTE documents, to download them when pasting.
 * @returns Detached content blocks, homework, and a plain-text rendition for events.
 */
export function eventContent(data: Partial<ItemData>, attached: LessonAttachment[] = [], sourceItem?: string) {
  let omitted = false
  const portable = (rows: LessonAttachment[] = []) => rows.flatMap((row) => {
    if (!validAttachments([row])) {
      return []
    }
    if (!row.providerName) {
      return [row]
    }
    if (data.schoolId && row.libraryId) {
      return [row]
    }
    const matches = attached.filter(a => a.providerName === row.providerName)
    if (data.schoolId && matches.length === 1) {
      return [matches[0]!]
    }
    if (data.schoolId && sourceItem) {
      return [row]
    }
    omitted = true
    return []
  })
  const blocks: JournalBlock[] = data.kind === 'lesson'
    ? blocksOf(data).map(block => ({
        ...(block.plannedCategory && { plannedCategory: block.plannedCategory }),
        title: block.title,
        ops: block.ops,
        attachments: portable(block.attachments)
      })).filter(block => block.plannedCategory || block.title.trim() || documentText(block.ops).trim() || block.attachments.length)
    : data.content?.trim() ? [{ title: '', ops: plainDocument(data.content), attachments: [] }] : []
  const assignments: Assignment[] = data.kind === 'lesson'
    ? assignmentsOf(data).map(row => ({
        text: row.text,
        due: row.due,
        attachments: portable(row.attachments)
      })).filter(row => row.text.trim() || row.attachments.length)
    : []
  const labels = (rows: LessonAttachment[] = []) => rows.map(row => row.url ? row.label + ' — ' + row.url : row.label)
  const paragraphs = blocks.map(b => [b.title, documentText(b.ops), ...labels(b.attachments)].filter(text => text.trim()).join('\n') || b.plannedCategory || '')
  if (assignments.length) {
    const work = assignments.map(row => [
      [row.text, assignmentDue(row.due)].filter(Boolean).join(' · '),
      ...labels(row.attachments)
    ].filter(Boolean).join('\n'))
    paragraphs.push(['Travail à faire', ...work].join('\n'))
  }
  // Vue proxies and editor operations must not be shared with the source or a later paste.
  return {
    schoolId: data.schoolId,
    sourceItem: data.schoolId ? sourceItem : undefined,
    source: data.lessonTitle?.trim() || data.title?.trim() || '',
    blocks: JSON.parse(JSON.stringify(blocks)) as JournalBlock[],
    assignments: JSON.parse(JSON.stringify(assignments)) as Assignment[],
    notes: paragraphs.join('\n\n'),
    omitted
  }
}

/**
 * Snapshot passed between copy and paste. The source school identifies school-bound resources in
 * the snapshot.
 */
export type EventContent = ReturnType<typeof eventContent>

/** A content already in the destination, with the PRONOTE type observed for it. */
export interface PriorBlock {
  id?: string
  /** Provider key of the observed type. */
  key?: string
  /** Type name observed in PRONOTE. */
  name?: string
}

/**
 * Replace a lesson's contents by pasted ones, keeping the PRONOTE identifiers of the existing contents
 * so that they are edited rather than deleted and recreated. A type that differs from the observed
 * one becomes a draft keyed by its provider key.
 */
export function replacedBlocks(pasted: JournalBlock[], previous: PriorBlock[]) {
  const drafts = new Map<string, string>()
  const blocks = pasted.map((block, i) => {
    const prior = previous[i]
    if (!prior?.id) {
      return block
    }
    // An untyped copy gets a fresh unassigned block if the existing one has a type.
    if ((!block.plannedCategory || block.plannedCategory === 'Aucune') && prior.name && prior.name !== 'Aucune') {
      return block
    }
    if (prior.key && block.plannedCategory && block.plannedCategory !== prior.name) {
      drafts.set(prior.key, block.plannedCategory)
    }
    return { ...block, id: prior.id, plannedCategory: undefined }
  })
  return { blocks, drafts }
}

/** PRONOTE documents that the destination cannot reference and that must be downloaded from the source. */
export function pronoteDownloads(content: EventContent, schoolId: string | undefined) {
  return [...content.blocks, ...content.assignments]
    .flatMap(part => part.attachments || [])
    .filter(file => file.providerName && (content.schoolId !== schoolId || !file.libraryId))
}

/**
 * Detach pasted documents from their school when the destination belongs to another one.
 *
 * @throws If a PRONOTE document cannot leave its school.
 */
export function portableToSchool(content: EventContent, schoolId: string | undefined) {
  if (content.schoolId === schoolId) {
    return
  }
  const documents = [...content.blocks, ...content.assignments].flatMap(part => part.attachments || [])
  if (documents.some(file => file.providerName)) {
    throw new Error('Collez ces documents PRONOTE dans une séance du même établissement.')
  }
  for (const link of documents) {
    delete link.libraryId
  }
}

/**
 * Paste a copy into a saved entry, as the editor would: after its contents and homework, or in their
 * place. An empty lesson is filled rather than appended to.
 *
 * @returns A new entry to save. The source and the snapshot are left untouched.
 * @throws If PRONOTE documents would change school.
 */
export function pastedEntry(data: ItemData, copy: EventContent, replace: boolean): ItemData {
  // Entries come from reactive state, which structuredClone cannot copy.
  const snapshot: EventContent = JSON.parse(JSON.stringify(copy))
  const next: ItemData = JSON.parse(JSON.stringify(data))
  if (next.kind !== 'lesson') {
    next.content = replace ? snapshot.notes : [next.content?.trim(), snapshot.notes].filter(Boolean).join('\n\n')
    return next
  }
  portableToSchool(snapshot, next.schoolId)
  const current = blocksOf(next)
  if (replace || (!current.length && snapshot.blocks.length)) {
    const previous = current.map((block) => {
      const key = block.id ? lessonCategoryKey(block.id) : undefined
      return { id: block.id, key, name: key ? next.lessonCategories?.find(category => category.key === key)?.name : undefined }
    })
    const { blocks, drafts } = replacedBlocks(snapshot.blocks, previous)
    setBlocks(next, blocks)
    next.categoryDrafts = Object.fromEntries(drafts)
  }
  else {
    setBlocks(next, [...current, ...snapshot.blocks])
  }
  next.assignments = [...(replace ? [] : assignmentsOf(next)), ...snapshot.assignments]
  next.homework = homeworkText(next.assignments)
  return next
}

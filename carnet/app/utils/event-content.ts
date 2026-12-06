import { type Assignment, assignmentsOf } from '../../shared/assignments.ts'
import { assignmentDue, blocksOf, type JournalBlock } from '../../shared/journal-blocks.ts'
import { documentText, type LessonAttachment, plainDocument, validAttachments } from '../../shared/lesson-document.ts'
import type { ItemData } from '../../shared/planner.ts'

export type EventClipboardAction = 'copy' | 'append' | 'replace'

/** Independent snapshot of the transferable contents of an open agenda entry. */
export function eventContent(data: Partial<ItemData>, attached: LessonAttachment[] = []) {
  let omitted = false
  const portable = (rows: LessonAttachment[] = []) => rows.flatMap((row) => {
    if (!validAttachments([row])) return []
    if (!row.providerName) return [row]
    if (data.schoolId && row.libraryId) return [row]
    const matches = attached.filter(a => a.providerName === row.providerName)
    if (data.schoolId && matches.length === 1) return [matches[0]!]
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
    source: data.lessonTitle?.trim() || data.title?.trim() || '',
    blocks: JSON.parse(JSON.stringify(blocks)) as JournalBlock[],
    assignments: JSON.parse(JSON.stringify(assignments)) as Assignment[],
    notes: paragraphs.join('\n\n'),
    omitted
  }
}

export type EventContent = ReturnType<typeof eventContent>

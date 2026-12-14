import {
  readFragment,
  documentText,
  plainDocument,
  type TextOp,
  type LessonAttachment
} from './lesson-document.ts'
import { decodeHTML } from 'entities'
import { parseDocument } from 'htmlparser2'
import { assignmentDate } from './journal-blocks.ts'
import { assignmentsOf, homeworkText, type Assignment } from './assignments.ts'
import type { ItemData } from './planner.ts'

const fold = (s: string) => s.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase().trim()

/** Classify a feed entry using its UID, category labels and summary. */
export function timetableKind(uid: string, categories: string[], title: string) {
  const labels = categories.map(fold)
  const council
    = /\bconseils? de classe\b/.test(fold(title)) || labels.some(x => /^conseils? de classe$/.test(x))
  if (labels.includes('agenda')) {
    return 'excluded'
  }
  if (/^(?:evenements?|ferie|vacances)-/i.test(uid)) {
    return 'excluded'
  }
  if (/^conseil(?:declasse)?-/i.test(uid)) {
    return 'council'
  }
  if (/^cours-/i.test(uid) || labels.some(x => /^cours(?:\s*-|$)/.test(x))) {
    return council ? 'council' : 'lesson'
  }
  if (labels.some(x => /^conseils? de classe$/.test(x))) {
    return 'council'
  }
  return 'unknown'
}

function plain(fragment: string) {
  const text = fragment
    .replace(/<(script|style)\b[^>]*>[\s\S]*?<\/\1\s*>/gi, '')
    .replace(/<br\b[^>]*>|<\/(?:div|p|li|h[1-6])\s*>/gi, '\n')
    .replace(/<!--[\s\S]*?-->|<\/?[a-z][\w:-]*(?:\s[^<>]*?)?\s*\/?>/gi, '')
  return decodeHTML(text)
    .replace(/\u00a0/g, ' ')
    .replace(/[ \t]+\n/g, '\n')
    .replace(/\n{3,}/g, '\n\n')
    .trim()
}

interface CalendarJournal {
  blocks: number
  content: string
  lessonTitle: string
  ops: TextOp[]
  attachments: LessonAttachment[]
  legacyContent: string
  assignments: Assignment[]
  /** Homework explicitly marked as due at this occurrence, never published as new work. */
  received: { given: string, text: string, attachments: LessonAttachment[] }[]
}

const metadataLine = /^\s*(?:accompagnants?|professeurs?|salles?|classes?|matières?|groupes?|parties? de classe)\s*:/i

// PRONOTE appends timetable fields as plain text alongside the teacher's HTML.
// A closing paragraph can be the only separator before the first field.
function withoutCalendarMetadata(fragment: string) {
  const nodes = parseDocument(fragment, { withStartIndices: true, withEndIndices: true }).children
  let cleaned = '', cursor = 0
  for (const node of nodes) {
    if (node.type !== 'text') {
      continue
    }
    const start = node.startIndex!, end = node.endIndex! + 1
    const raw = fragment.slice(start, end)
    const prior = node.prev
    const startsLine = !prior || (prior.type === 'tag' && /^(?:div|p|br|li|ul|ol|table|h[1-6])$/.test(prior.name))
    const kept = raw.split('\n').filter((line, i) =>
      (!i && !startsLine) || !metadataLine.test(decodeHTML(line))
    ).join('\n')
    if (kept === raw) {
      continue
    }
    cleaned += fragment.slice(cursor, start) + kept
    cursor = end
  }
  return cleaned + fragment.slice(cursor)
}

// Reproduce stored imports so refresh can distinguish those values from local edits.
function formerMetadataFilter(fragment: string) {
  return fragment.split('\n').filter(line =>
    !/^(?:accompagnants?|professeurs?|salles?|classes?|matière|groupe|partie de classe)\s*:/i.test(line)
  ).join('\n')
}

/**
 * Teacher exports contain one top-level bold heading per content or assignment.
 * "Donné le" is work received in an earlier lesson and due in this one.
 */
export function calendarJournal(description: string, extractFileNames = true): CalendarJournal | undefined {
  return parseCalendarJournal(description, extractFileNames, withoutCalendarMetadata)
}

function parseCalendarJournal(description: string, extractFileNames: boolean, cleanFragment: (html: string) => string): CalendarJournal | undefined {
  const text = description.replace(/\r/g, '')
  const headings = [...text.matchAll(/^\s*<strong\b[^>]*>([^<>]{0,500}?)<\/strong>/gim)]
  if (!headings.length) {
    return
  }
  const legacy: string[] = [],
    ops: TextOp[] = [],
    attachments: LessonAttachment[] = [],
    assignments: Assignment[] = [],
    received: CalendarJournal['received'] = []
  let lessonTitle = '',
    blocks = 0
  for (const [index, heading] of headings.entries()) {
    const title = plain(heading[1]!).replace(/\s*:\s*$/, '')
    const given = /^donn[ée]e? le\s+(\d.+)$/i.exec(title)
    const fragment = cleanFragment(text.slice(heading.index! + heading[0].length, headings[index + 1]?.index))
    // PRONOTE appends file names outside the rich-text HTML, one per line.
    // The teacher's own mentions of files inside a paragraph stay in the text.
    const endOfMarkup = fragment.lastIndexOf('>') + 1
    const tail = fragment.slice(endOfMarkup).trim()
    const names = tail.split(/\n/).map(line => decodeHTML(line).trim()).filter(Boolean)
    const fileTail = extractFileNames && endOfMarkup > 0 && names.length > 0 && names.every(name =>
      name.length <= 500 && !/[<>:/\\?*|]/.test(name)
      && /\.(?:pdf|docx?|od[tps]|xlsx?|pptx?|rtf|txt|csv|zip|sb[23]|ggb|py|png|jpe?g|gif|webp|svg|mp[34]|wav|ogg|mov|webm)$/i.test(name))
    const bodyHtml = fileTail ? fragment.slice(0, endOfMarkup) : fragment
    const { ops: body, attachments: links } = readFragment(bodyHtml)
    if (fileTail) {
      links.push(...names.map(label => ({ label, providerName: label })))
    }
    if (given) {
      const work = plain(bodyHtml)
      if (work || links.length) {
        received.push({ given: given[1]!.trim(), text: work, attachments: links })
      }
      continue
    }
    for (const link of links) {
      if (!attachments.some(a => a.label === link.label && a.url === link.url)) {
        attachments.push(link)
      }
    }
    const due = /^pour le\s+(.+)$/i.exec(title)
    if (due) {
      const work = plain(bodyHtml)
      if (work) {
        assignments.push({ text: work, due: due[1]!.trim() })
      }
      continue
    }
    const label = /^contenu(?:s)?(?: de la séance)?$/i.test(title) ? '' : title
    const former = [label, plain(fragment)].filter(Boolean).join('\n')
    if (former) {
      legacy.push(former)
    }
    if (!blocks) {
      lessonTitle = label
    }
    else if (label) {
      ops.push({ insert: label }, {
        insert: '\n',
        attributes: {
          header: 2
        }
      })
    }
    if (documentText(body)) {
      ops.push(...body)
    }
    blocks++
  }
  if (!ops.length) {
    ops.push(...plainDocument(''))
  }
  return {
    blocks,
    lessonTitle,
    content: documentText(ops),
    ops,
    attachments,
    legacyContent: legacy.join('\n\n'),
    assignments,
    received
  }
}

/** Only the feed fields needed to recognise an unchanged journal on a later read. */
interface JournalSource {
  /** Last description containing a parseable journal. */
  sourceDescription: string
  /** Links supplied alongside that description, which may resolve otherwise bare file names. */
  sourceAttachments?: LessonAttachment[]
}

type CalendarSnapshot = JournalSource & { lastJournal?: JournalSource }

/** A timetable refresh may omit the journal even when the previous export contained it. */
function journalSource(data?: ItemData): JournalSource | undefined {
  const source = data?.sourceSnapshot as CalendarSnapshot | undefined
  return source?.lastJournal ?? source
}

/** Prefer a downloadable link from ATTACH or X-ALT-DESC over a bare name in the body. */
function calendarFiles(source: LessonAttachment[] = [], journal?: CalendarJournal) {
  const files: LessonAttachment[] = []
  for (const a of [...source, ...(journal?.attachments || [])]) {
    if (!files.some(r => (r.url && r.url === a.url) || (r.label === a.label && (!a.url || !r.url)))) {
      files.push(a)
    }
  }
  return files
}

/** Rebuild the same section that was imported, including documents outside DESCRIPTION. */
export function importedCalendarJournal(data: ItemData) {
  const source = journalSource(data)
  const journal = calendarJournal(String(source?.sourceDescription || ''))
  return journal && { ...journal, attachments: calendarFiles(source?.sourceAttachments, journal) }
}

/** Work due today belongs to a different occurrence and does not establish a journal here. */
export function hasCalendarEntries(journal?: CalendarJournal) {
  return Boolean(journal?.blocks || journal?.assignments.length)
}

/**
 * Select only linked occurrences needing a detailed read. Older imports could lose
 * their comparison snapshot when a heading disappeared. Their remaining rich text
 * is a reason to compare, never proof that it is safe to discard a local draft.
 */
export function needsJournalReview(data: ItemData): boolean {
  if (data.kind !== 'lesson' || !data.fromFeed || !data.schoolId || data.sourceCalendarKind === 'excluded'
    || data.sourceStatus === 'absent' || data.sourceStatus === 'cancelled') {
    return false
  }
  if (data.journalRefreshNeeded) {
    return true
  }
  const source = data.sourceSnapshot as CalendarSnapshot | undefined
  if (source?.lastJournal) {
    return hasCalendarEntries(calendarJournal(String(source.lastJournal.sourceDescription || '')))
  }
  // Avoid parsing every rich-text export during a manual refresh of the notebook.
  return !!source && !data.nativeJournalRead && !data.contentId && !data.plannedCategory && !data.additionalContents
    && !/<strong\b/i.test(source.sourceDescription) && !!(data.lessonTitle || data.content)
    && Array.isArray(data.assignments) && Array.isArray(data.attachments)
    && !!data.contentOps && documentText(data.contentOps) === data.content
}

/** Merge unambiguously identified feed content while retaining the teacher's local edits. */
export function applyCalendarJournal(data: ItemData, previous: ItemData | undefined, incoming: ItemData) {
  const description = String(incoming.sourceDescription || '')
  const next = calendarJournal(description)
  const previousSource = journalSource(previous)
  const oldDescription = String(previousSource?.sourceDescription || '')
  let before = description === oldDescription ? next : calendarJournal(oldDescription)
  const removed = previous?.schoolId && previous.fromFeed && before
    && ((before.blocks && !next?.blocks) || (before.assignments.length && !next?.assignments.length))
  if (before && (!next || removed)) {
    // Keep a single comparison baseline across gaps. The current timetable, including its
    // raw description, must still be used for room changes and homework due today.
    const lastJournal: JournalSource = { sourceDescription: oldDescription, sourceAttachments: previousSource?.sourceAttachments }
    data.sourceSnapshot = { ...incoming, lastJournal }
    if (removed) {
      data.journalRefreshNeeded = true
    }
    return
  }
  if (previous?.nativeJournalRead === true) {
    if (!next) {
      return
    }
    // A linked teacher can read the original blocks. The calendar may deliver text
    // before documents, and applying either would look like a local edit against the
    // last native version. Request a read only for occurrences whose content changed.
    const oldFiles = calendarFiles(previousSource?.sourceAttachments, before)
    const nextFiles = calendarFiles(incoming.sourceAttachments, next)
    if (previous.schoolId && previous.fromFeed) {
      const textChanged = (before?.blocks ?? 0) !== next.blocks || (next.blocks > 0
        && (before?.lessonTitle !== next.lessonTitle || JSON.stringify(before?.ops) !== JSON.stringify(next.ops)))
      if (textChanged || JSON.stringify(oldFiles) !== JSON.stringify(nextFiles)) {
        data.journalRefreshNeeded = true
      }
    }
    // Standalone imports have no teacher session. Only a single, unchanged text
    // block without documents can be updated safely from the calendar alone.
    else if (!oldFiles.length && !nextFiles.length && !previous.attachments?.length && before?.blocks === 1 && next.blocks === 1
      && !previous.additionalContents?.length && previous.contentId && data.lessonTitle === before.lessonTitle
      && data.content === before.content && JSON.stringify(data.contentOps) === JSON.stringify(before.ops)) {
      data.lessonTitle = next.lessonTitle
      data.content = next.content
      data.contentOps = next.ops
    }
    if (!before || description === oldDescription) {
      return
    }
    const work = assignmentsOf(previous)
    if (work.length === 1 && before.assignments.length === 1 && next.assignments.length === 1) {
      const task = work[0]!, old = before.assignments[0]!, updated = next.assignments[0]!
      if (task.id && task.text === old.text && (old.due === updated.due || old.text === updated.text)) {
        const result = { ...task, text: updated.text }
        if (assignmentDate(old.due) && assignmentDate(task.due) === assignmentDate(old.due) && assignmentDate(updated.due)) {
          result.due = updated.due
        }
        data.assignments = [result]
        data.homework = result.text
      }
    }
    return
  }
  const local = previous ? assignmentsOf(previous) : []
  const matchesWork = (rows: Assignment[]) =>
    JSON.stringify(local) === JSON.stringify(rows)
    || (previous?.assignments === undefined && previous?.homework === homeworkText(rows))
  let uneditedWork = matchesWork(before?.assignments ?? [])
  if (before && previous && (previous.content !== before.content || !uneditedWork)) {
    for (const extractFileNames of [true, false]) {
      const former = parseCalendarJournal(oldDescription, extractFileNames, formerMetadataFilter)
      if (!former) {
        continue
      }
      if (matchesWork(former.assignments)) {
        uneditedWork = true
      }
      if (previous.content !== before.content && (previous.content === former.content
        || (previous.lessonTitle === undefined && previous.content === former.legacyContent))) {
        before = former
      }
      if (uneditedWork && previous.content === before.content) {
        break
      }
    }
  }
  // The calendar flattens all content into one document. Never combine a draft with
  // another version's title, formatting or files. Homework remains independent.
  const oldFiles = calendarFiles(previousSource?.sourceAttachments, before)
  const sameFiles = previous?.attachments === undefined || JSON.stringify(previous.attachments) === JSON.stringify(oldFiles)
  const sameTitle = previous?.lessonTitle === undefined || previous.lessonTitle === (before?.lessonTitle ?? '')
  const unedited
    = previous?.content === undefined
      || previous.content === (before?.content ?? '')
      || (previous.lessonTitle === undefined && previous.content === before?.legacyContent)
  const preservedFormat
    = previous?.contentOps
      && before
      && JSON.stringify(previous.contentOps) !== JSON.stringify(before.ops)
      && documentText(previous.contentOps) === previous.content
  if (sameTitle && unedited && !preservedFormat && sameFiles && !previous?.additionalContents?.length) {
    data.attachments = calendarFiles(incoming.sourceAttachments, next)
    if (next) {
      data.lessonTitle = next.lessonTitle
      data.content = next.content
      data.contentOps = next.ops
    }
  }
  if (!next) {
    return
  }
  if (
    (previous?.assignments === undefined && previous?.homework === undefined)
    || uneditedWork
  ) {
    data.assignments = next.assignments
    data.homework = homeworkText(next.assignments)
  }
}

import { libraryResources } from './document-library.ts'
import { reviseJournalText } from './journal-text.ts'
import { parseDocument } from 'htmlparser2'
import { documentHtml, escapeDocumentText, isAlignment, lessonColor, readFragment, webUrl, type LessonAttachment } from '../../shared/lesson-document.ts'
import { assignmentDate, type JournalBlock } from '../../shared/journal-blocks.ts'
import { journalCategoryName } from '../../shared/teacher-journal.ts'
import type { Assignment } from '../../shared/assignments.ts'
import type { DeviceJournalPage } from './device-journal.ts'

type Row = Record<string, unknown>
/** Structured lesson content and homework obtained from the same journal page. */
export type Section = { content: JournalBlock[], homework: Assignment[] }
function value(x: unknown) {
  return (x as { V?: unknown } | null)?.V
}
function rows(x: unknown) {
  return (value(x) || []) as Row[]
}
function reference(x: unknown) {
  const r = value(x) as Row | undefined
  return r?.N ? { N: r.N, G: r.G } : undefined
}
function attachment(row: Row): LessonAttachment {
  const label = String(row.L || '')
  const url = row.url || label
  return row.G === 0 && webUrl(url) ? { label, url } : { label, providerName: label }
}
function embeddedLinks(row?: Row) {
  return readFragment(String(value(row?.descriptif) ?? '')).attachments
}
/** Compare visible file metadata independently of the current catalogue reference. */
export function sameFile(a: LessonAttachment, b: LessonAttachment) {
  return a.label === b.label && a.url === b.url && a.providerName === b.providerName && a.fileId === b.fileId
}
function documents(row: Row, library?: ReadonlyMap<string, LessonAttachment>) {
  const files = rows(row.ListePieceJointe).map((native) => {
    const file = attachment(native)
    const resource = typeof native.N === 'string' && library?.get(native.N)
    return resource && sameFile(file, resource) ? resource : file
  })
  for (const link of embeddedLinks(row)) {
    if (!files.some(file => sameFile(file, link))) {
      files.push(link)
    }
  }
  return files
}
function separateDocuments(row: Row | undefined, desired: LessonAttachment[]) {
  const inline = embeddedLinks(row)
  if (inline.some(link => !desired.some(file => sameFile(file, link)))) {
    throw Error('Ce lien est intégré au texte d’origine. Modifiez-le dans PRONOTE.')
  }
  return desired.filter(
    file =>
      !inline.some(link => sameFile(file, link))
      || rows(row?.ListePieceJointe).some(f => sameFile(attachment(f), file))
  )
}
/** Convert native journal rows to editable content blocks and assignments. */
export function readSection(page: DeviceJournalPage): Section {
  const library = new Map(libraryResources(page.library || []).map(r => [r.attachment.libraryId, r.attachment]))
  return {
    content: page.contents.map(block => ({
      id: String(block.N),
      title: String(block.L || ''),
      ops: readFragment(String(value(block.descriptif) ?? '')).ops,
      attachments: documents(block, library)
    })),
    homework: (page.assignments || []).map((work, i) => {
      const row = page.work[i]!,
        files = documents(row, library)
      return { id: String(row.N), ...work, ...(files.length > 0 && { attachments: files }) }
    })
  }
}
function same(a: unknown, b: unknown) {
  return JSON.stringify(a) === JSON.stringify(b)
}
function simpleBlock(b: Row) {
  return (
    !b.referenceProgression && !b.executionQCM && !b.infosDS && !rows(b.listeExecutionQCM).length && !b.genreLienDS
  )
}
/**
 * Match the lesson editor's font without adding space before the first line.
 * Heading and script sizes remain relative to this font.
 */
function journalHtml(ops: JournalBlock['ops']) {
  return '<div style="font-family: Arial, sans-serif; font-size: 13px">' + documentHtml(ops, 'compact') + '</div>'
}

/** A full rewrite is allowed only for CSS declarations that round-trip through the editor. */
function supportedStyle(declaration: string, tag: string) {
  const [property, value, ...extra] = declaration.toLowerCase().split(':').map(part => part.trim())
  if (!value || extra.length) {
    return false
  }
  switch (property) {
    case 'color':
    case 'background-color':
      return !!lessonColor(value)
    case 'text-align':
      return isAlignment(value)
    case 'margin':
      // Only the compact layout's list and heading reset can be regenerated.
      return ['ol', 'ul', 'h1', 'h2', 'h3'].includes(tag) && (value === '0' || value === '0px')
    case 'font-family':
      return /^(?:arial|"arial"|'arial')(?:\s*,\s*sans-serif)?$/.test(value)
    case 'font-size':
      return value === '13px'
    case 'font-weight':
      return /^(bold|[6-9]00)$/.test(value)
    case 'font-style':
      return value === 'italic'
    case 'text-decoration':
    case 'text-decoration-line':
      return value === 'underline' || value === 'line-through'
    default:
      return false
  }
}

function safeFormatting(html: string) {
  const allowed = (children: ReturnType<typeof parseDocument>['children']): boolean =>
    children.every(
      n =>
        n.type === 'text'
        || (n.type === 'tag'
          && [
            'div',
            'p',
            'br',
            'strong',
            'b',
            'i',
            'em',
            'u',
            's',
            'strike',
            'del',
            'sup',
            'sub',
            'ol',
            'ul',
            'li',
            'h1',
            'h2',
            'h3',
            'font',
            'span'
          ].includes(n.name)
          && Object.entries(n.attribs).every(([name, value]) =>
            (n.name === 'font' && name === 'color' && !!lessonColor(value))
            || (name === 'align' && ['div', 'p', 'li', 'h1', 'h2', 'h3'].includes(n.name) && isAlignment(value))
            || (name === 'style' && value.split(';').filter(x => x.trim()).every(rule => supportedStyle(rule, n.name)))
          )
          && allowed(n.children))
    )
  return allowed(parseDocument(html).children)
}
/** Build a comparable representation of formatted text operations. */
export function normalizedOps(ops: JournalBlock['ops']) {
  return documentHtml(ops)
}
/** Normalize one journal section before deciding whether an edit is pending. */
export function normalizedSection(field: keyof Section, parts: JournalBlock[] | Assignment[], includeIds = true, includeLibraryIds = true) {
  const files = (attachments: LessonAttachment[]) =>
    attachments.map(a => [a.label, a.url, a.fileId, a.providerName, ...(includeLibraryIds && a.libraryId ? [a.libraryId] : [])])
  return field === 'content'
    ? (parts as JournalBlock[]).map(b => [
        includeIds ? b.id || '' : '',
        b.title,
        b.plannedCategory || '',
        normalizedOps(b.ops),
        files(b.attachments)
      ])
    : (parts as Assignment[]).map(w => [
        includeIds ? w.id || '' : '',
        w.text,
        assignmentDate(w.due) || w.due || '',
        files(w.attachments || [])
      ])
}
/** Compare equivalent teacher-visible content across different provider representations. */
export function sameSection(field: keyof Section, a: JournalBlock[] | Assignment[], b: JournalBlock[] | Assignment[]) {
  // Older imports carry only the label. Compare identifiers when both sides know them.
  return same(normalizedSection(field, a, true, false), normalizedSection(field, b, true, false))
    && a.every((part, i) => (part.attachments || []).every((file, j) => {
      const other = b[i]?.attachments?.[j]?.libraryId
      return !file.libraryId || !other || file.libraryId === other
    }))
}

const dateValue = (iso: string) => ({ _T: 7, V: iso.split('-').reverse().join('/') + ' 0:0:0' })
const htmlValue = (s: string) => ({ _T: 21, V: s })
type Upload = { row: Row, fileId: string, name: string }
type Plan = { edits: Row[], documents: Row[], uploads: Upload[] }
function fileChanges(old: Row[], desired: LessonAttachment[], plan: Plan, temporaryId: () => number, library: Map<string, LessonAttachment>) {
  const used = new Set<Row>(),
    edits: Row[] = []
  for (const file of desired) {
    const matches = old.filter(
      r =>
        !used.has(r)
        && (!file.libraryId || r.N === file.libraryId)
        && attachment(r).label === file.label
        && attachment(r).url === file.url
        && attachment(r).providerName === file.providerName
        && !file.fileId
    )
    if (matches.length > 1) {
      throw Error('Plusieurs documents ont le même nom dans ce contenu.')
    }
    if (matches[0]) {
      used.add(matches[0])
      continue
    }
    if (file.libraryId) {
      const known = library.get(file.libraryId)
      if (!known || !sameFile(known, file)) {
        throw Error('Ce document a changé dans la bibliothèque PRONOTE. Sélectionnez-le à nouveau.')
      }
      if (edits.some(row => row.N === file.libraryId) || [...used].some(row => row.N === file.libraryId)) {
        throw Error('Ce document figure déjà dans ce contenu.')
      }
      // Only create the association. An existing resource must never enter the global upload or deletion list.
      edits.push({ N: file.libraryId, E: 1, G: file.url ? 0 : 1, L: known.label, estUnLienInterne: false, ...(known.url && { url: known.url }) })
      continue
    }
    if (file.providerName) {
      throw Error('Ce document doit être sélectionné dans son contenu d’origine.')
    }
    const edit: Row = {
      N: temporaryId(),
      E: 1,
      G: file.url ? 0 : 1,
      L: file.label,
      ...(file.url && { url: file.url })
    }
    if (file.fileId) {
      plan.uploads.push({ row: edit, fileId: file.fileId, name: file.label })
    }
    edits.push(edit)
    plan.documents.push(edit)
  }
  for (const f of old) {
    if (!used.has(f)) {
      edits.push({ N: f.N, G: f.G, E: 3 })
    }
  }
  return edits
}
/** Compute the native changes needed to apply edits to the selected section. */
export function sectionChange(
  page: DeviceJournalPage,
  field: keyof Section,
  desired: JournalBlock[] | Assignment[],
  categories?: ReadonlyMap<string, Row>
): Plan {
  const previous = readSection(page)
  const raw = field === 'content' ? page.contents : page.work
  const known = previous[field]
  if (field === 'homework' && !page.assignments) {
    throw Error('Travail à faire indisponible.')
  }
  const plan: Plan = { edits: [], documents: [], uploads: [] }
  const library = new Map(libraryResources(page.library || []).map(r => [r.attachment.libraryId, r.attachment]))
  let nextId = -1000
  const temporaryId = () => --nextId
  const kept = new Set<string>()
  for (const part of desired) {
    const idx = part.id ? known.findIndex(b => b.id === part.id) : -1
    if (part.id && (idx < 0 || kept.has(part.id))) {
      throw Error('Un élément du cahier a changé.')
    }
    if (part.id) {
      kept.add(part.id)
    }
    if (
      idx >= 0
      && (part.attachments || []).every(file => !file.libraryId || rows(raw[idx]?.ListePieceJointe).some(r => r.N === file.libraryId))
      && sameSection(field, [part] as JournalBlock[] | Assignment[], [known[idx]!] as JournalBlock[] | Assignment[])
    ) {
      continue
    }
    const before = raw[idx]
    const edit: Row = before ? { N: before.N, E: 2 } : { N: temporaryId(), E: 1 }
    if (before?.descriptif != null && typeof value(before.descriptif) !== 'string') {
      throw Error('Le format de cette description nécessite PRONOTE.')
    }
    if (before && !simpleBlock(before)) {
      throw Error('Cet élément est lié à une évaluation ou une progression dans PRONOTE.')
    }
    if (field === 'content') {
      const block = part as JournalBlock,
        prior = previous.content[idx]
      const oldHtml = String(value(before?.descriptif) || '')
      const bodyChanged = !prior || normalizedOps(block.ops) !== normalizedOps(prior.ops)
      let html = oldHtml
      if (bodyChanged) {
        const rebuilt = journalHtml(block.ops)
        const preserved = safeFormatting(oldHtml) && normalizedOps(readFragment(rebuilt).ops) === normalizedOps(block.ops)
          ? rebuilt
          : reviseJournalText(oldHtml, block.ops)
        if (preserved === undefined) {
          throw Error('Envoi interrompu pour préserver la mise en forme d’origine. Modifiez ce contenu directement dans PRONOTE.')
        }
        html = preserved
      }
      let category: Row = reference(before?.categorie) || { N: 0 }
      if (!before && block.plannedCategory && categories) {
        const requested = categories.get(block.plannedCategory) ?? (block.plannedCategory === 'Aucune' ? { N: 0 } : undefined)
        if (!requested) {
          throw Error('Le type « ' + block.plannedCategory + ' » n’est pas proposé par cet établissement.')
        }
        category = requested
      }
      Object.assign(edit, {
        L: block.title,
        Descriptif: htmlValue(html),
        Categorie: category,
        parcoursEducatif: before?.parcoursEducatif ?? -1,
        ...(before?.objectifs != null && { objectifs: before.objectifs })
      })
      const files = fileChanges(
        rows(before?.ListePieceJointe),
        separateDocuments(before, block.attachments),
        plan,
        temporaryId, library
      )
      if (files.length) {
        edit.ListeDocumentsJoints = files
      }
    }
    else {
      const work = part as Assignment
      if (
        (!work.text.trim() && !work.attachments?.length)
        || (before && (before.estPourTous !== true || before.estProfDuCours !== true || before.ressource))
      ) {
        throw Error('Ce devoir ne permet pas cette modification.')
      }
      const date = assignmentDate(work.due || previous.homework[idx]?.due || page.nextDue)
      if (!date) {
        throw Error('Choisissez une échéance valide pour le devoir.')
      }
      const files = fileChanges(
        rows(before?.ListePieceJointe),
        separateDocuments(before, work.attachments || []),
        plan,
        temporaryId, library
      )
      if (files.length) {
        edit.ListeDocumentsJoints = files
      }
      const textChanged = !before || work.text !== previous.homework[idx]?.text
      if (
        textChanged
        && before
        && (!safeFormatting(String(value(before.descriptif) || ''))
          || readFragment(String(value(before.descriptif) || '')).ops.some(op => op.attributes))
      ) {
        throw Error('La mise en forme de ce devoir nécessite PRONOTE.')
      }
      // Homework is plain text displayed inside PRONOTE's grid. Inherit its
      // typography and row height, including when a pasted task gets a new ID.
      const description = textChanged
        ? htmlValue(escapeDocumentText(work.text).replaceAll('\n', '<br>'))
        : before?.descriptif ?? htmlValue('')
      Object.assign(edit, {
        Date: dateValue(date),
        Descriptif: description,
        estPourTous: true,
        avecMiseEnForme: before?.avecMiseEnForme ?? false,
        genreRendu: before?.genreRendu ?? 0,
        duree: before?.duree ?? 0,
        niveauDifficulte: before?.niveauDifficulte ?? 0
      })
    }
    edit.ListeThemes = rows(before?.ListeThemes).map(t => ({ N: t.N, G: t.G }))
    plan.edits.push(edit)
  }
  for (const b of raw) {
    if (!kept.has(String(b.N))) {
      if (!simpleBlock(b) || (field === 'homework' && (b.estProfDuCours !== true || b.estPourTous !== true || b.ressource))) {
        throw Error('Cet élément ne peut pas être supprimé depuis le carnet.')
      }
      plan.edits.push({ N: b.N, E: 3 })
    }
  }
  return plan
}

// PRONOTE adds display metadata on reread. Compare the teacher's persisted values
// and the identities of previously attached files, including the untouched section.
function intact(
  previous: Row,
  current: Row,
  field: keyof Section,
  bodyChanged: boolean,
  desired: LessonAttachment[]
) {
  if (!bodyChanged && !same(value(previous.descriptif), value(current.descriptif))) {
    return false
  }
  const properties
    = field === 'content'
      ? ['parcoursEducatif', 'objectifs']
      : ['estPourTous', 'estProfDuCours', 'ressource', 'avecMiseEnForme', 'genreRendu', 'duree', 'niveauDifficulte']
  if (properties.some(key => previous[key] != null && !same(previous[key], current[key]))) {
    return false
  }
  if (
    reference(previous.categorie)?.N !== reference(current.categorie)?.N
    || !same(
      rows(previous.ListeThemes).map(t => t.N),
      rows(current.ListeThemes).map(t => t.N)
    )
  ) {
    return false
  }
  const kept = rows(previous.ListePieceJointe).filter(row =>
    desired.some(file => (!file.libraryId || file.libraryId === row.N) && sameFile(attachment(row), file))
  )
  return kept.every(row =>
    rows(current.ListePieceJointe).some(
      f => f.N === row.N && f.G === row.G && sameFile(attachment(f), attachment(row))
    )
  )
}
/** Verify a publication against a fresh read, including fields that must survive the write. */
export function publicationMatches(
  field: keyof Section,
  wants: JournalBlock[] | Assignment[],
  page: DeviceJournalPage,
  before: DeviceJournalPage
) {
  const remote = readSection(page),
    previous = readSection(before)
  const other = field === 'content' ? 'homework' : 'content'
  const oldRows = field === 'content' ? before.contents : before.work
  const newRows = field === 'content' ? page.contents : page.work
  const untouched = field === 'content' ? before.work : before.contents
  const afterUntouched = field === 'content' ? page.work : page.contents
  // PRONOTE can supply empty defaults on creation. Existing private fields must survive exactly.
  const metadataChanged = before.initial
    ? Boolean(page.journal.commentairePrive || page.journal.noteProchaineSeance || rows(page.journal.listeElementsProgrammeCDT).length)
    : ['commentairePrive', 'noteProchaineSeance', 'listeElementsProgrammeCDT'].some(key => !same(before.journal[key], page.journal[key]))
  if (
    (before.journal.N && before.journal.N !== page.journal.N)
    || metadataChanged
    || !sameSection(other, remote[other], previous[other])
    || untouched.some((row) => {
      const saved = afterUntouched.find(b => b.N === row.N)
      return !saved || !intact(row, saved, other, false, documents(row))
    })
  ) {
    return false
  }
  const remaining = [...remote[field]]
  for (const part of wants) {
    const match = remaining.findIndex((r) => {
      if (part.id ? part.id !== r.id : previous[field].some(b => b.id === r.id)) {
        return false
      }
      const original = oldRows.find(b => b.N === part.id)
      const saved = newRows.find(b => b.N === r.id)
      if (!saved || part.attachments?.some(file => file.libraryId && !rows(saved.ListePieceJointe).some(
        row => row.N === file.libraryId && sameFile(attachment(row), file)
      ))) {
        return false
      }
      if (original) {
        const bodyChanged
          = field === 'homework'
            ? (part as Assignment).text !== previous.homework.find(w => w.id === part.id)?.text
            : normalizedOps((part as JournalBlock).ops)
              !== normalizedOps(previous.content.find(b => b.id === part.id)!.ops)
        if (!intact(original, saved, field, bodyChanged, part.attachments || [])) {
          return false
        }
      }
      if (field === 'homework') {
        const a = part as Assignment,
          b = r as Assignment
        const old = previous.homework.find(w => w.id === a.id)
        return (
          same(
            (a.attachments || []).map(f => [f.label, f.url]).sort(),
            (b.attachments || []).map(f => [f.label, f.url]).sort()
          )
          && a.text === b.text
          && assignmentDate(a.due || old?.due || before.nextDue) === assignmentDate(b.due)
        )
      }
      const a = part as JournalBlock,
        b = r as JournalBlock
      return (
        a.title === b.title
        && (Boolean(original) || !a.plannedCategory || journalCategoryName(saved.categorie) === a.plannedCategory)
        && normalizedOps(a.ops) === normalizedOps(b.ops)
        && same(
          a.attachments.map(f => [f.label, f.url || f.label]).sort(),
          b.attachments.map(f => [f.label, f.url || f.label]).sort()
        )
      )
    })
    if (match < 0) {
      return false
    }
    remaining.splice(match, 1)
  }
  return !remaining.length
}

/** Whether the journal already has an effective publication date in the instance's time zone. */
export function alreadyVisible(page: DeviceJournalPage, today: string) {
  const date = assignmentDate(page.publication)
  return Boolean(date && date <= today)
}

/** Pick an existing nonempty section to publish when no content edits are needed. */
export function draftSection(page: DeviceJournalPage): keyof Section | undefined {
  if (!page.journal.N || page.journal.verrouille !== false || !page.assignments) {
    return
  }
  const parts = readSection(page)
  if (parts.content.some(b => b.title || b.attachments.length || b.ops.some(o => o.insert.trim()))) {
    return 'content'
  }
  if (parts.homework.some(w => w.text.trim() || w.attachments?.length)) {
    return 'homework'
  }
}

/**
 * Keep existing dates unless explicitly changed. An undated journal follows the
 * teacher's PRONOTE preference. Switching back to automatic never hides a
 * journal already visible to students.
 */
export function publicationDate(page: DeviceJournalPage, today: string, requested?: string) {
  const current = assignmentDate(page.publication)
  if (requested === undefined) {
    return current
  }
  if (requested === 'automatic' || requested === 'immediate') {
    return alreadyVisible(page, today) ? current : requested === 'immediate' ? assignmentDate(today) : undefined
  }
  return assignmentDate(requested)
}

/** Detect when publishing this field would expose other material sooner than PRONOTE currently plans. */
export function publishesOtherDrafts(page: DeviceJournalPage, field: keyof Section, today: string, requested?: string) {
  const current = assignmentDate(page.publication), target = publicationDate(page, today, requested)
  // A visible journal shows nothing new, and a later date never reveals the other parts earlier.
  if (target === current || alreadyVisible(page, today) || (current && target && target >= current)) {
    return false
  }
  const parts = readSection(page)
  return (
    (field === 'content'
      ? parts.homework.length > 0
      : parts.content.some(b => b.title || b.attachments.length || b.ops.some(o => o.insert.trim())))
    || rows(page.journal.listeElementsProgrammeCDT).length > 0
  )
}

/** Apply a publication to the current revision, upload required documents and verify it by rereading. */
export async function publishSection(options: {
  page: DeviceJournalPage
  field: keyof Section
  desired: JournalBlock[] | Assignment[]
  categories?: ReadonlyMap<string, Row>
  today: string
  /** Explicit visibility override: automatic, immediate or an ISO day. Omit to keep the provider setting. */
  publishOn?: string
  whole: boolean
  current: () => Promise<boolean>
  read: () => Promise<DeviceJournalPage | undefined>
  upload: (fileId: string, name: string) => Promise<string>
  save: (change: Row, files: Row[]) => Promise<unknown>
}) {
  const { page, field, desired } = options
  const today = assignmentDate(options.today)
  const publishedOn = today && publicationDate(page, today, options.publishOn)
  if (!today || (!publishedOn && options.publishOn !== undefined && options.publishOn !== 'automatic')
    || (value(page.journal.datePublication) && !assignmentDate(page.publication))) {
    throw Error('Date de publication invalide.')
  }
  if (page.journal.verrouille !== false || (publishesOtherDrafts(page, field, today, options.publishOn) && !options.whole)) {
    throw Error('L’envoi de ce cahier nécessite une confirmation.')
  }
  const plan = sectionChange(page, field, desired, options.categories ?? new Map())
  const sameDate = publishedOn === assignmentDate(page.publication)
  if (!plan.edits.length) {
    if (sameDate || draftSection(page) !== field) {
      throw Error('Aucune modification à envoyer.')
    }
    if (!sameSection(field, desired, readSection(page)[field])) {
      throw Error('Les versions de cette rubrique diffèrent encore.')
    }
  }
  for (const f of plan.uploads) {
    f.row.IDFichier = await options.upload(f.fileId, f.name)
  }
  const fresh = await options.read()
  if (!fresh || fresh.initial !== page.initial || !same([fresh.journal, fresh.nextDue], [page.journal, page.nextDue]) || !(await options.current())) {
    return { status: 'changed' as const }
  }
  const references = desired.flatMap(part => part.attachments || []).filter(file => file.libraryId)
  if (references.length) {
    const catalog = new Map(libraryResources(fresh.library || []).map(r => [r.attachment.libraryId, r.attachment]))
    if (references.some(file => !catalog.has(file.libraryId!) || !sameFile(catalog.get(file.libraryId!)!, file))) {
      return { status: 'changed' as const }
    }
  }
  const j = page.journal
  await options.save(
    {
      N: j.N || -1,
      E: j.N ? 2 : 1,
      Publie: !!publishedOn,
      ...(publishedOn && { DatePublication: sameDate ? j.datePublication : dateValue(publishedOn) }),
      commentairePrive: j.commentairePrive,
      noteProchaineSeance: j.noteProchaineSeance,
      ...(plan.edits.length && { [field === 'content' ? 'Contenus' : 'ListeTravauxAFaire']: plan.edits })
    },
    plan.documents
  )
  const after = await options.read()
  if (
    !after
    || (page.initial && (after.initial || !after.journal.N || after.journal.N === '0'))
    || (value(after.journal.datePublication) && !assignmentDate(after.publication))
    || assignmentDate(after.publication) !== publishedOn
    || !publicationMatches(field, desired, after, page)
  ) {
    return { status: 'unconfirmed' as const }
  }
  return { status: 'confirmed' as const, page: after }
}

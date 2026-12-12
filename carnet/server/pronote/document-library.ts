import { assignmentDate } from '../../shared/journal-blocks.ts'
import { validAttachments, validLibraryId, webUrl } from '../../shared/lesson-document.ts'

import { libraryExtension, type LibraryEdit, type LibraryResource } from '../../shared/document-library.ts'

type Row = Record<string, unknown>

/** Read the native catalogue, distinguishing an unavailable catalogue from an empty one. */
export function libraryRows(page: unknown): Row[] | undefined {
  const list = (page as { ListeDocumentsJoints?: { V?: unknown } } | undefined)?.ListeDocumentsJoints?.V
  return Array.isArray(list) ? list.filter((r): r is Row => !!r && typeof r === 'object' && !Array.isArray(r)) : undefined
}

/** Keep only ordinary downloadable files and external web links. No session URL leaves the server. */
export function libraryResources(rows: Row[]): LibraryResource[] {
  const resources = new Map<string, LibraryResource>()
  const duplicates = new Set<string>()
  for (const row of rows) {
    if (!validLibraryId(row.N) || typeof row.L !== 'string' || !row.L.trim() || row.L.length > 500) {
      continue
    }
    const url = row.url || row.L
    if (row.G !== 1 && (row.G !== 0 || !webUrl(url))) {
      continue
    }
    if (resources.has(row.N)) {
      duplicates.add(row.N)
    }
    const rawDate = (row.Date as { V?: unknown } | undefined)?.V
    const date = typeof rawDate === 'string' ? assignmentDate(rawDate.trim().split(/\s+/, 1)[0]) : undefined
    resources.set(row.N, {
      attachment: { label: row.L, libraryId: row.N, ...(row.G === 1 ? { providerName: row.L } : { url: String(url) }) },
      ...(date && { date }),
      manageable: row.modifiable !== false,
      sameClass: row.PourClasse === true, sameSubject: row.PourMatiere === true, progression: row.issuProgression === true
    })
  }
  for (const id of duplicates) {
    resources.delete(id)
  }
  return [...resources.values()].sort((a, b) => (b.date || '').localeCompare(a.date || '') || a.attachment.label.localeCompare(b.attachment.label, 'fr', { numeric: true }))
}

/** Validate the client snapshot before reading or writing any provider data. */
export function validLibraryEdit(value: unknown): value is LibraryEdit {
  if (!value || typeof value !== 'object') {
    return false
  }
  const edit = value as LibraryEdit
  if (!validAttachments([edit.file]) || !validLibraryId(edit.file.libraryId)) {
    return false
  }
  if (edit.operation === 'delete') {
    return edit.name === undefined && (edit.confirmation === undefined || (typeof edit.confirmation === 'string' && edit.confirmation.length <= 2048))
  }
  if (edit.operation !== 'rename' || edit.confirmation !== undefined || typeof edit.name !== 'string'
    || !edit.name.trim() || edit.name !== edit.name.trim() || edit.name.length > 500 || [...edit.name].some(c => c.charCodeAt(0) < 32)) {
    return false
  }
  const ext = libraryExtension(edit.file)
  return !edit.file.providerName || (!/[\\/]/.test(edit.name) && edit.name.endsWith(ext) && edit.name.length > ext.length)
}

type LibraryPage = { rows: Row[], writable: boolean }

/** Apply a single catalogue operation through the normal teacher flow and confirm it with a new read. */
export async function editLibraryResource<T extends LibraryPage>(
  first: T, edit: LibraryEdit, read: () => Promise<T>,
  save: (change: Row, confirmed: boolean) => Promise<unknown>,
  fail: (status: number, message: string) => never
): Promise<{ page: T, confirmation?: string }> {
  const { file } = edit
  const rows = first.rows.filter(row => row.N === file.libraryId)
  const resource = rows.length === 1 ? libraryResources(rows)[0] : undefined
  if (!resource || resource.attachment.label !== file.label || resource.attachment.url !== file.url || resource.attachment.providerName !== file.providerName) {
    return fail(409, 'Cette ressource a changé dans PRONOTE. Rouvrez la bibliothèque.')
  }
  if (!first.writable || !resource.manageable) {
    return fail(403, 'PRONOTE ne permet pas de modifier cette ressource.')
  }
  const native = rows[0]!
  if (edit.operation === 'rename' && first.rows.some(r => r.N !== file.libraryId && r.L === edit.name)) {
    return fail(409, 'Ce nom existe déjà dans la bibliothèque PRONOTE.')
  }
  if (edit.operation === 'rename' && edit.name === file.label) {
    return { page: first }
  }
  const change = {
    N: native.N, G: native.G, E: edit.operation === 'delete' ? 3 : 2,
    L: edit.name ?? file.label, ...(file.url && { url: file.url }),
    ...(native.estUnLienInterne !== undefined && { estUnLienInterne: native.estUnLienInterne }),
    ...(native.ressource != null && { ressource: native.ressource })
  }
  const report = await save(change, false) as Row | undefined
  const pending = report?.listeFichiersSuppressionAConfirmer as { V?: unknown } | undefined
  if (pending && !Array.isArray(pending.V)) {
    return fail(409, 'Ouvrez PRONOTE pour vérifier les éléments concernés par cette suppression.')
  }
  if (pending && Array.isArray(pending.V) && pending.V.length) {
    const requested = pending.V as Row[]
    const messages = report?._messagesErreur_
    const warning = Array.isArray(messages) && messages.every(m => typeof m === 'string') ? messages.join(' ').trim() : ''
    if (edit.operation !== 'delete' || requested.length !== 1 || requested[0]?.N !== file.libraryId
      || (requested[0].G !== undefined && requested[0].G !== native.G) || !warning || warning.length > 2048) {
      return fail(409, 'Ouvrez PRONOTE pour vérifier les éléments concernés par cette suppression.')
    }
    if (edit.confirmation !== warning) {
      return { page: first, confirmation: warning }
    }
    await save(change, true)
  }
  const page = await read()
  const matches = page.rows.filter(row => row.N === file.libraryId)
  const updated = matches.length === 1 ? libraryResources(matches)[0]?.attachment : undefined
  const confirmed = edit.operation === 'delete' ? !matches.length : updated?.label === edit.name && updated?.url === file.url && matches[0]?.G === native.G
  if (!confirmed) {
    return fail(409, 'PRONOTE n’a pas confirmé la modification. Rouvrez la bibliothèque pour vérifier la ressource.')
  }
  return { page }
}

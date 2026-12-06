import { assignmentDate } from '../../shared/journal-blocks.ts'
import { validLibraryId, webUrl } from '../../shared/lesson-document.ts'

import type { LibraryResource } from '../../shared/document-library.ts'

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
    if (!validLibraryId(row.N) || typeof row.L !== 'string' || !row.L.trim() || row.L.length > 500) continue
    const url = row.url || row.L
    if (row.G !== 1 && (row.G !== 0 || !webUrl(url))) continue
    if (resources.has(row.N)) duplicates.add(row.N)
    const rawDate = (row.Date as { V?: unknown } | undefined)?.V
    const date = typeof rawDate === 'string' ? assignmentDate(rawDate.trim().split(/\s+/, 1)[0]) : undefined
    resources.set(row.N, {
      attachment: { label: row.L, libraryId: row.N, ...(row.G === 1 ? { providerName: row.L } : { url: String(url) }) },
      ...(date && { date }),
      sameClass: row.PourClasse === true, sameSubject: row.PourMatiere === true, progression: row.issuProgression === true
    })
  }
  for (const id of duplicates) resources.delete(id)
  return [...resources.values()].sort((a, b) => (b.date || '').localeCompare(a.date || '') || a.attachment.label.localeCompare(b.attachment.label, 'fr', { numeric: true }))
}

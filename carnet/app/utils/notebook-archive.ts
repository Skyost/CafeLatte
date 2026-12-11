import type { PlannerItem } from '#shared/planner'
import { portable, archiveFiles, validateArchiveItems, type NotebookArchive } from '#shared/notebook-archive'

const maxFile = 8 * 1024 * 1024
function encode(bytes: Uint8Array) {
  let binary = ''
  for (let i = 0; i < bytes.length; i += 0x8000) {
    binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000))
  }
  return btoa(binary)
}
/** Decode bytes previously validated against their archive digest. */
export function decodeArchiveFile(encoded: string) {
  return Uint8Array.from(atob(encoded), c => c.charCodeAt(0))
}
async function verifyFile(id: string, bytes: Uint8Array<ArrayBuffer>) {
  const hash = await crypto.subtle.digest('SHA-256', bytes)
  if (!bytes.length || bytes.length > maxFile || Array.from(new Uint8Array(hash), b => b.toString(16).padStart(2, '0')).join('') !== id) {
    throw Error('Une pièce jointe de la sauvegarde est incomplète ou endommagée.')
  }
}
/**
 * Export active, portable records and read each referenced attachment once.
 * Excluded timetable entries and deletion markers stay out of the archive.
 * @returns A JSON Blob once every referenced file has passed size and digest checks.
 * @throws If an attachment is missing or its bytes do not match the stored digest.
 */
export async function createArchive(rows: PlannerItem[], readFile: (id: string) => Promise<Blob>) {
  const items = rows.filter(row => !row.deleted && row.data.sourceCalendarKind !== 'excluded')
    .map(({ id, data }) => ({ id, data: portable(data) }))
  validateArchiveItems(items)
  const archive: NotebookArchive = { format: 'cafe-latte', version: 1, items, files: {} }
  for (const id of archiveFiles(items)) {
    const blob = await readFile(id)
    const bytes = new Uint8Array(await blob.arrayBuffer())
    await verifyFile(id, bytes)
    archive.files[id] = encode(bytes)
  }
  return new Blob([JSON.stringify(archive)], { type: 'application/json' })
}
/**
 * Parse and validate a v1 backup before starting any writes. Validate records,
 * require the exact set of referenced files, then check each decoded digest.
 * Callers can inspect the resulting portable data before choosing to restore it.
 */
export async function readArchive(file: File): Promise<NotebookArchive> {
  let archive: NotebookArchive
  try {
    archive = JSON.parse(await file.text())
  }
  catch { throw Error('Le fichier ne contient pas une sauvegarde JSON lisible.') }
  if (archive?.format !== 'cafe-latte' || archive.version !== 1 || !Array.isArray(archive.items)
    || !archive.files || typeof archive.files !== 'object' || Array.isArray(archive.files)) {
    throw Error('Ce format de sauvegarde Café Latte n’est pas pris en charge.')
  }
  validateArchiveItems(archive.items)
  const files = archiveFiles(archive.items)
  if (files.size !== Object.keys(archive.files).length) {
    throw Error('La liste des pièces jointes est incomplète ou incohérente.')
  }
  for (const id of files) {
    const encoded = archive.files[id]
    if (typeof encoded !== 'string' || encoded.length > 4 * Math.ceil(maxFile / 3) || !/^[A-Za-z0-9+/]+={0,2}$/.test(encoded)) {
      throw Error('Une pièce jointe est absente ou illisible.')
    }
    await verifyFile(id, decodeArchiveFile(encoded))
  }
  return archive
}

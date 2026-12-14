import { webUrl, type LessonAttachment } from '../../shared/lesson-document'
import { type EventContent, pronoteDownloads } from './event-content'

function localFiles() {
  return new Promise<IDBDatabase>((resolve, reject) => {
    const req = indexedDB.open('cafe-latte-documents', 1)
    req.onupgradeneeded = () => req.result.createObjectStore('files')
    req.onsuccess = () => resolve(req.result)
    req.onerror = () => reject(req.error)
  })
}
async function localFile(id: string, blob?: Blob): Promise<Blob | undefined> {
  const db = await localFiles()
  try {
    return await new Promise((resolve, reject) => {
      const tx = db.transaction('files', blob ? 'readwrite' : 'readonly'),
        store = tx.objectStore('files')
      const req = blob ? store.put(blob, id) : store.get(id)
      tx.oncomplete = () => resolve(blob || req.result)
      tx.onabort = () => reject(tx.error)
      tx.onerror = () => reject(tx.error)
    })
  }
  finally {
    db.close()
  }
}
/** Delete staged attachment bytes for a finished draft or a signed-out account. */
export async function clearDraftFiles(prefix: string) {
  const db = await localFiles()
  try {
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction('files', 'readwrite')
      tx.objectStore('files').delete(IDBKeyRange.bound(prefix, prefix + '\uffff'))
      tx.oncomplete = () => resolve()
      tx.onabort = () => reject(tx.error)
    })
  }
  finally { db.close() }
}
/** Local notebook documents use bare SHA-256 keys. Preserve staged uploads belonging to online accounts. */
export async function clearLocalDocuments() {
  const db = await localFiles()
  try {
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction('files', 'readwrite')
      const store = tx.objectStore('files')
      const keys = store.openKeyCursor()
      keys.onsuccess = () => {
        const cursor = keys.result
        if (!cursor) {
          return
        }
        if (typeof cursor.key === 'string' && /^[a-f0-9]{64}$/.test(cursor.key)) {
          store.delete(cursor.key)
        }
        cursor.continue()
      }
      tx.oncomplete = () => resolve()
      tx.onabort = () => reject(tx.error)
    })
  }
  finally { db.close() }
}
/** Snapshot pending uploads referenced by a copy before its source draft is closed. */
export async function copiedDraftFiles(prefix: string | undefined, ids: Set<string>) {
  const files = new Map<string, Blob>()
  if (prefix) {
    for (const id of ids) {
      const blob = await localFile(prefix + id)
      if (blob) {
        files.set(id, blob)
      }
    }
  }
  return files
}

/** Give the destination draft its own copy of pending uploads, using their content hashes. */
export async function pasteDraftFiles(prefix: string, files: Map<string, Blob>) {
  for (const [id, blob] of files) {
    await localFile(prefix + id, blob)
  }
}

/**
 * Keep pasted documents that were still pending in their source draft, before an entry referencing
 * them is saved without an editor: in this browser for the local notebook, otherwise in the account.
 */
export async function storePastedFiles(files: Map<string, Blob>, local: boolean, request: ReturnType<typeof useWorkspace>['accountRequest']) {
  for (const [id, blob] of files) {
    if (local) {
      await localFile(id, blob)
    }
    else if ((await request<{ id: string }>('files', 'POST', blob)).id !== id) {
      throw Error('Le transfert d’une pièce jointe est incomplet.')
    }
  }
}

/** Upload staged files just before saving. A retry sends the same content hashes. */
export async function uploadDraftFiles(prefix: string, ids: Set<string>, request: ReturnType<typeof useWorkspace>['accountRequest'], check: () => void) {
  for (const id of ids) {
    const file = await localFile(prefix + id)
    if (!file) {
      continue
    }
    check()
    const result = await request<{ id: string }>('files', 'POST', file)
    if (result.id !== id) {
      throw Error('Le transfert d’une pièce jointe est incomplet.')
    }
  }
}
/** Persist a file in IndexedDB or upload it to the account and return its attachment reference. */
export async function addLessonFile(
  file: File,
  local: boolean,
  request: ReturnType<typeof useWorkspace>['accountRequest'],
  draftPrefix?: string
): Promise<LessonAttachment> {
  if (!file.size || file.size > 8 * 1024 * 1024) {
    throw Error('Choisissez un fichier non vide de 8 Mo maximum.')
  }
  let fileId: string
  if (local || draftPrefix) {
    fileId = await fileHash(file)
    await localFile((draftPrefix || '') + fileId, file)
  }
  else {
    fileId = (await request<{ id: string }>('files', 'POST', file)).id
  }
  return { label: file.name, fileId }
}
/** SHA-256 content identifier of a notebook document. */
async function fileHash(blob: Blob) {
  const digest = await crypto.subtle.digest('SHA-256', await blob.arrayBuffer())
  return Array.from(new Uint8Array(digest), v => v.toString(16).padStart(2, '0')).join('')
}
/**
 * Turn the PRONOTE documents of a copy that the destination cannot reference into links or notebook
 * files, downloaded through the lesson they were copied from. The copy itself is left untouched.
 *
 * @param progress - Told before each download, as « Récupération de … », to keep the teacher informed.
 * @returns The content to paste and the bytes of the new files, by content hash.
 */
export async function downloadPastedDocuments(content: EventContent, schoolId: string | undefined,
  request: ReturnType<typeof useWorkspace>['accountRequest'], progress?: (text: string) => void) {
  const pasted: EventContent = JSON.parse(JSON.stringify(content))
  const files = new Map<string, Blob>()
  const pending = pronoteDownloads(pasted, schoolId)
  if (!pending.length || !content.sourceItem) {
    return { content: pasted, files }
  }
  const fetched = new Map<string, LessonAttachment>()
  const keyOf = (file: LessonAttachment) => JSON.stringify([file.providerName, file.libraryId])
  const total = new Set(pending.map(keyOf)).size
  for (const file of pending) {
    const key = keyOf(file)
    let copy = fetched.get(key)
    if (!copy) {
      progress?.('Récupération de « ' + file.label + ' » dans PRONOTE' + (total > 1 ? ' (' + (fetched.size + 1) + '/' + total + ')' : '') + '…')
      const document = await readPronoteDocument(file, content.sourceItem, request)
      if (typeof document === 'string') {
        copy = { label: file.label, url: document }
      }
      else {
        if (document.size > 8 * 1024 * 1024) {
          throw Error('« ' + file.label + ' » dépasse la limite de huit mégaoctets.')
        }
        const fileId = await fileHash(document)
        files.set(fileId, document)
        copy = { label: file.label, fileId }
      }
      fetched.set(key, copy)
    }
    delete file.providerName
    delete file.libraryId
    Object.assign(file, copy)
  }
  return { content: pasted, files }
}
/** Fetch stored bytes without triggering a browser download. */
export async function readLessonFile(id: string, local: boolean, request: ReturnType<typeof useWorkspace>['accountRequest']) {
  const blob = local ? await localFile(id) : await request<Blob>('files/' + id, 'GET', undefined, true)
  if (!blob) {
    throw Error('Ce fichier n’est plus disponible sur cet appareil.')
  }
  return blob
}
/** Download the referenced file using its display name. */
export async function downloadLessonFile(a: LessonAttachment, local: boolean, request: ReturnType<typeof useWorkspace>['accountRequest'], draftPrefix?: string) {
  if (!a.fileId) {
    return
  }
  const staged = draftPrefix && await localFile(draftPrefix + a.fileId)
  saveBlob(staged || await readLessonFile(a.fileId, local, request), a.label)
}
/** Read a document through the teacher journal that owns it. */
export async function readPronoteDocument(a: LessonAttachment, itemId: string | undefined, request: ReturnType<typeof useWorkspace>['accountRequest']) {
  const file = await request<{ bytes?: string, name?: string, url?: string }>(
    'integrations/teacher',
    'POST',
    { action: 'resource', itemId, name: a.providerName, libraryId: a.libraryId }
  )
  if (webUrl(file.url)) {
    return file.url
  }
  if (file.bytes) {
    return pronoteDocument(file.bytes, file.name || a.label)
  }
  throw new Error('PRONOTE n’a pas transmis ce document.')
}
/** Identify previewable PRONOTE files from their bytes, even when the label has no extension. */
function pronoteDocument(base64: string, name: string) {
  const binary = atob(base64)
  let type = 'application/octet-stream'
  if (binary.startsWith('%PDF-')) {
    type = 'application/pdf'
  }
  else if (binary.startsWith('\x89PNG\r\n\x1a\n')) {
    type = 'image/png'
  }
  else if (binary.startsWith('\xff\xd8\xff')) {
    type = 'image/jpeg'
  }
  else if (binary.startsWith('GIF87a') || binary.startsWith('GIF89a')) {
    type = 'image/gif'
  }
  else if (binary.startsWith('RIFF') && binary.slice(8, 12) === 'WEBP') {
    type = 'image/webp'
  }
  return new File([Uint8Array.from(binary, c => c.charCodeAt(0))], name, { type })
}
/** Start a named browser download and release the temporary URL once it has been used. */
export function saveBlob(blob: Blob, label: string) {
  const url = URL.createObjectURL(blob),
    anchor = document.createElement('a')
  anchor.download = label
  anchor.href = url
  anchor.click()
  setTimeout(() => URL.revokeObjectURL(url), 60000)
}

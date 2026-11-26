import type { LessonAttachment } from '../../shared/lesson-document'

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
/** Upload staged files just before saving. A retry sends the same content hashes. */
export async function uploadDraftFiles(prefix: string, ids: Set<string>, request: ReturnType<typeof useWorkspace>['accountRequest'], check: () => void) {
  for (const id of ids) {
    const file = await localFile(prefix + id)
    if (!file) continue
    check()
    const result = await request<{ id: string }>('files', 'POST', file)
    if (result.id !== id) throw Error('Le transfert d’une pièce jointe est incomplet.')
  }
}
/** Persist a file in IndexedDB or upload it to the account and return its attachment reference. */
export async function addLessonFile(
  file: File,
  local: boolean,
  request: ReturnType<typeof useWorkspace>['accountRequest'],
  draftPrefix?: string
): Promise<LessonAttachment> {
  if (!file.size || file.size > 8 * 1024 * 1024)
    throw Error('Choisissez un fichier non vide de 8 Mo maximum.')
  let fileId: string
  if (local || draftPrefix) {
    const digest = await crypto.subtle.digest('SHA-256', await file.arrayBuffer())
    fileId = Array.from(new Uint8Array(digest), v => v.toString(16).padStart(2, '0')).join('')
    await localFile((draftPrefix || '') + fileId, file)
  }
  else {
    fileId = (await request<{ id: string }>('files', 'POST', file)).id
  }
  return { label: file.name, fileId }
}
/** Fetch stored bytes without triggering a browser download. */
export async function readLessonFile(id: string, local: boolean, request: ReturnType<typeof useWorkspace>['accountRequest']) {
  const blob = local ? await localFile(id) : await request<Blob>('files/' + id, 'GET', undefined, true)
  if (!blob) throw Error('Ce fichier n’est plus disponible sur cet appareil.')
  return blob
}
/** Download the referenced file using its display name. */
export async function downloadLessonFile(a: LessonAttachment, local: boolean, request: ReturnType<typeof useWorkspace>['accountRequest'], draftPrefix?: string) {
  if (!a.fileId) return
  const staged = draftPrefix && await localFile(draftPrefix + a.fileId)
  saveBlob(staged || await readLessonFile(a.fileId, local, request), a.label)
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

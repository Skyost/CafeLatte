import { computed, shallowRef } from 'vue'
import type { EventContent } from './event-content'

interface EventCopy {
  content: EventContent
  /** Bytes of documents that were still waiting to be uploaded in the source draft, by content hash. */
  files: Map<string, Blob>
}

// Copies stay inside this tab and this notebook: the system clipboard is never read or written,
// so the browser never asks for clipboard access.
const snapshot = shallowRef<EventCopy>()
let generation = 0

/** Last content copied in this tab, ready to paste into another event. */
export const copiedEvent = computed(() => snapshot.value)

/** Forget the copy, including one whose files are still being gathered. */
export function clearEventClipboard() {
  generation++
  snapshot.value = undefined
}

/** Install a snapshot once all its files are available. Returns false if the notebook changed meanwhile. */
export async function copyEvent(content: EventContent, files: Promise<Map<string, Blob>>) {
  const session = ++generation
  const blobs = await files
  if (session !== generation) {
    return false
  }
  snapshot.value = { content, files: blobs }
  return true
}

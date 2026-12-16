import { computed, shallowRef } from 'vue'
import { ClipboardPaste, Replace, Send } from '@lucide/vue'
import type { EventContent, EventPasteAction } from './event-content'

/** Keep plain pastes separate from explicit PRONOTE sends in both OpenVue menus. */
export function pasteMenuItems(appendLabel: string, disabled: boolean, canSend: boolean, choose: (action: EventPasteAction) => void) {
  return [
    { label: appendLabel, glyph: ClipboardPaste, disabled, command: () => choose({ replace: false, send: false }) },
    { label: 'Coller et remplacer', glyph: Replace, disabled, command: () => choose({ replace: true, send: false }) },
    ...canSend
      ? [
          { separator: true },
          { label: 'Coller et envoyer', glyph: Send, disabled, command: () => choose({ replace: false, send: true }) },
          { label: 'Coller, remplacer et envoyer', glyph: Send, disabled, command: () => choose({ replace: true, send: true }) }
        ]
      : []
  ]
}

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

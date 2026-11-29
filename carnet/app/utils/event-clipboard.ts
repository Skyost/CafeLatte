import { computed, ref, shallowRef } from 'vue'
import type { EventContent } from './event-content'

const markerType = 'application/x-cafe-latte-event'
const webMarker = 'web ' + markerType

interface EventCopy {
  content: EventContent
  files: Map<string, Blob>
  marker?: string
}

// The rich data and draft files belong to this notebook. Only its marker and plain text leave the tab.
const snapshot = shallowRef<EventCopy>()
const needsCheck = ref(false)
let generation = 0
let awaitingWriteEvent = false

/** Only advertise a paste while this copy is known to belong to the current clipboard. */
export const copiedEvent = computed(() => needsCheck.value ? undefined : snapshot.value)

/** Forget both the last snapshot and any file transfer still completing. */
export function clearEventClipboard() {
  generation++
  awaitingWriteEvent = false
  snapshot.value = undefined
  needsCheck.value = false
}

/** Keep plain text available to other apps and mark it when the browser supports custom formats. */
async function writeClipboard(notes: string) {
  if (typeof ClipboardItem !== 'undefined' && ClipboardItem.supports?.(webMarker)) {
    try {
      const marker = crypto.randomUUID()
      await navigator.clipboard.write([new ClipboardItem({
        'text/plain': new Blob([notes], { type: 'text/plain' }),
        [webMarker]: new Blob([marker], { type: markerType })
      })])
      return marker
    }
    catch { /* Try the text-only clipboard below. */ }
  }
  // Restricted and self-hosted browsers can still transfer a draft inside the focused notebook.
  if (navigator.clipboard?.writeText) {
    try {
      await navigator.clipboard.writeText(notes)
      return null
    }
    catch { /* No system change event is expected when writing fails. */ }
  }
}

/** Install a snapshot only after all its files are available in the same notebook. */
export async function copyEvent(content: EventContent, files: Promise<Map<string, Blob>>) {
  const session = generation
  awaitingWriteEvent = !!navigator.clipboard
  const [marker, blobs] = await Promise.all([writeClipboard(content.notes), files])
  if (session !== generation) return false
  if (marker === undefined) awaitingWriteEvent = false
  snapshot.value = { marker: marker ?? undefined, content, files: blobs }
  return !!await currentEventCopy()
}

/** Inspect only Café Latte's marker, using read access previously granted to this origin. */
export async function currentEventCopy() {
  const clip = snapshot.value
  if (!clip) return
  const session = generation
  let matches = !needsCheck.value
  if (clip.marker) {
    try {
      const permission = await navigator.permissions.query({ name: 'clipboard-read' as PermissionName })
      if (permission.state === 'granted') {
        matches = false
        const item = (await navigator.clipboard.read()).find(item => item.types.includes(webMarker))
        matches = !!item && await (await item.getType(webMarker)).text() === clip.marker
      }
    }
    catch { /* Without a readable marker, only an uninterrupted copy inside the tab is usable. */ }
  }
  if (session !== generation || snapshot.value !== clip || !document.hasFocus()) return
  if (!matches) clearEventClipboard()
  else {
    needsCheck.value = false
    return clip
  }
}

/** Follow native copy/cut and focus changes between editors, without polling or requesting access. */
export function observeEventClipboard() {
  const listeners = new AbortController()
  const options = { signal: listeners.signal, capture: true }
  const leave = () => {
    generation++
    awaitingWriteEvent = false
    needsCheck.value = !!snapshot.value
  }
  const resume = () => {
    void currentEventCopy()
  }
  let lastChange: bigint | undefined
  const changed = (event: Event) => {
    const { changeId } = event as Event & { changeId?: bigint }
    if (changeId !== undefined && changeId === lastChange) return
    lastChange = changeId
    // A write also triggers this event. Browsers can omit custom formats from its list of types.
    if (awaitingWriteEvent) {
      awaitingWriteEvent = false
      resume()
    }
    else {
      clearEventClipboard()
    }
  }
  document.addEventListener('copy', clearEventClipboard, options)
  document.addEventListener('cut', clearEventClipboard, options)
  window.addEventListener('blur', leave, { signal: listeners.signal })
  window.addEventListener('focus', resume, { signal: listeners.signal })
  document.addEventListener('visibilitychange', () => document.hidden ? leave() : resume(), options)
  navigator.clipboard?.addEventListener?.('clipboardchange', changed, options)
  return () => {
    listeners.abort()
    clearEventClipboard()
  }
}

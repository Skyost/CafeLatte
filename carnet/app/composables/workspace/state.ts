import { computed, ref, shallowRef } from 'vue'
import type { JournalConflict } from '#shared/journal'
import type { PlannerItem } from '#shared/planner'
import { visibleNotebookItems } from '#shared/lesson-visibility'
import { ApiError } from '~/utils/api-response'
import { clearEventClipboard } from '~/utils/event-clipboard'
import { errorText } from '~/utils/planner'

/** Notebook open in this browser, or the step reached while choosing one. */
export const mode = ref<'loading' | 'unavailable' | 'signed-out' | 'local' | 'account'>('loading')
export const hasLocalNotebook = ref<boolean>()
export const email = ref('')
export const erasedNotice = ref('')
/** Every stored entry, including deleted ones and visibility rules. */
export const records = ref<PlannerItem[]>([])
export const timetableLoaded = ref(false)
/** Entries shown in the notebook. */
export const items = computed(() => visibleNotebookItems(records.value))
export const feedConnected = ref(false)
export const schoolCalendar = ref(false)
export const journalState = ref<{
  status: string
  pulled: number
  pushed: number
  pending: number
  pendingItems?: string[]
  conflicts: number
  conflictsVersion?: string
}>()
export const conflicts = ref<JournalConflict[]>([])
export const pending = ref(0)
export const busy = computed(() => pending.value > 0)
export const error = shallowRef<unknown>()
export const syncError = shallowRef<unknown>()
const currentError = computed(() => error.value ?? syncError.value)
export const displayError = computed(() => currentError.value ? errorText(currentError.value) : '')
export const connectionLost = computed(() => currentError.value instanceof ApiError && currentError.value.code === 'connection')

/**
 * Counters that tie asynchronous work to the notebook that started it. `generation` changes with
 * the open notebook, `refresh` with each full reload, and `cursor` is the last applied page of changes.
 */
export const ticket = { generation: 0, refresh: 0, cursor: 0 }

const resets: (() => void)[] = []
/** Forget a module’s private state whenever the open notebook is closed. */
export function onClear(reset: () => void) {
  resets.push(reset)
}
/** Close the open notebook and forget everything read from it. */
export function clear() {
  ++ticket.generation
  ++ticket.refresh
  ticket.cursor = 0
  timetableLoaded.value = false
  syncError.value = undefined
  clearEventClipboard()
  mode.value = 'signed-out'
  records.value = []
  email.value = ''
  feedConnected.value = false
  schoolCalendar.value = false
  journalState.value = undefined
  conflicts.value = []
  for (const reset of resets) {
    reset()
  }
}

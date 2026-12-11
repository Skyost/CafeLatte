import type { PlannerItem } from '#shared/planner'
import { errorText } from '~/utils/planner'

/**
 * Fetch journal details for the selected school lesson once the account timetable
 * has loaded. The watcher is keyed by lesson ID, account and explicit retries.
 * Selecting a different lesson keeps late failures out of the new card.
 *
 * @returns The current read error and a refresh function, also called on reconnect.
 */
export function useUpcomingJournal(selected: () => PlannerItem | undefined) {
  const { mode, email, timetableLoaded, previewLesson } = useWorkspace()
  const id = computed(() => {
    const item = selected()
    return mode.value === 'account' && timetableLoaded.value && item?.data.schoolId ? item.id : undefined
  })
  const issue = ref('')
  const retry = ref(0)
  watch([id, email, retry], ([itemId], _, onCleanup) => {
    issue.value = ''
    if (!itemId) {
      return
    }
    let active = true
    onCleanup(() => {
      active = false
    })
    void previewLesson(itemId).catch((error) => {
      if (active) {
        issue.value = errorText(error)
      }
    })
  }, { immediate: true })
  function refresh() {
    retry.value++
  }
  onMounted(() => window.addEventListener('online', refresh))
  onUnmounted(() => window.removeEventListener('online', refresh))
  return { issue, refresh }
}

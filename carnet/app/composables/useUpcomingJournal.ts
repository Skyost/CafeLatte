import type { PlannerItem } from '#shared/planner'

/**
 * Fetch journal details for the selected school lesson once the account timetable
 * has loaded. The watcher is keyed by lesson ID, account and explicit retries.
 * Selecting a different lesson keeps late failures out of the new card.
 *
 * @returns The original API failure (including the school to reconnect), reading state
 * and a retry that bypasses the preview cache after a failure.
 */
export function useUpcomingJournal(selected: () => PlannerItem | undefined) {
  const { mode, email, timetableLoaded, previewLesson, readLesson } = useWorkspace()
  const id = computed(() => {
    const item = selected()
    return mode.value === 'account' && timetableLoaded.value && item?.data.schoolId ? item.id : undefined
  })
  const issue = shallowRef<unknown>()
  const reading = ref(false)
  const retry = ref(0)
  watch([id, email, retry], async ([itemId, owner], previous, onCleanup) => {
    // Keep an error visible while retrying the same lesson, never while switching accounts or lessons.
    if (itemId !== previous?.[0] || owner !== previous?.[1]) {
      issue.value = undefined
    }
    reading.value = Boolean(itemId)
    if (!itemId) {
      return
    }
    let active = true
    onCleanup(() => {
      active = false
    })
    try {
      await (issue.value ? readLesson(itemId) : previewLesson(itemId))
      if (active) {
        issue.value = undefined
      }
    }
    catch (error) {
      if (active) {
        issue.value = error
      }
    }
    finally {
      if (active) {
        reading.value = false
      }
    }
  }, { immediate: true })
  function refresh() {
    if (!reading.value && !teacherReconnectPortal(issue.value)) {
      retry.value++
    }
  }
  onMounted(() => window.addEventListener('online', refresh))
  onUnmounted(() => window.removeEventListener('online', refresh))
  return { issue, reading, refresh }
}

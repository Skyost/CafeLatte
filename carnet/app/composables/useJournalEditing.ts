const editingPreference = 'cafe-latte.agenda.journal-editing'
const sendPreference = 'cafe-latte.agenda.send-on-save'

/**
 * Share the journal editing layout and its automatic sending to PRONOTE between the agenda and
 * the inline editor. Both choices stay on this browser.
 */
export function useJournalEditing() {
  const editing = useState('agenda-journal-editing', () => false)
  const sendOnSave = useState('agenda-send-on-save', () => false)
  onMounted(() => {
    editing.value = localStorage.getItem(editingPreference) === 'true'
    sendOnSave.value = localStorage.getItem(sendPreference) === 'true'
  })
  watch(editing, value => localStorage.setItem(editingPreference, String(value)), { flush: 'sync' })
  watch(sendOnSave, value => localStorage.setItem(sendPreference, String(value)), { flush: 'sync' })
  return { editing, sendOnSave }
}

/**
 * Display labels paired with the persisted day/week keys. The agenda and account preferences edit
 * the same choice.
 */
export const agendaRangeOptions = [
  { label: 'Jour', value: 'day' },
  { label: 'Semaine', value: 'week' }
]

const preference = 'cafe-latte.agenda.range'

/** Share the selected day or week view between agenda controls. */
export function useAgendaRange() {
  const range = useState<'day' | 'week'>('agenda-range', () => 'day')
  onMounted(() => {
    range.value = localStorage.getItem(preference) === 'week' ? 'week' : 'day'
  })
  watch(range, value => localStorage.setItem(preference, value), { flush: 'sync' })
  return range
}

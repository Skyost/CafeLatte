import { publicHolidayTerritories, territoryForZone, type HolidayTerritory } from '#shared/public-holidays'
import { holidayAt } from '#shared/school-holidays'
import { dateKey } from '~/utils/planner'

/** Labels are independent because a public holiday can fall within a school break. */
export interface AgendaHoliday {
  vacation?: string
  publicHoliday?: string
}

const preference = 'cafe-latte.public-holiday-territory'
type Selection = HolidayTerritory | 'auto' | 'off'

/** Calendar annotations shared by the daily sheet, weekly grid and month picker. */
export function useAgendaHolidays() {
  const school = useSchoolHolidays()
  const selection = ref<Selection>('auto')
  const initialized = ref(false)
  onMounted(() => {
    const saved = localStorage.getItem(preference)
    if (saved && (saved === 'off' || Object.hasOwn(publicHolidayTerritories, saved)))
      selection.value = saved as Selection
    initialized.value = true
  })
  watch(selection, value => localStorage.setItem(preference, value))
  const automaticTerritory = computed(() => territoryForZone(school.zone.value))
  const territory = computed(() => {
    if (!initialized.value) return 'off'
    return selection.value === 'auto' ? automaticTerritory.value : selection.value
  })
  const { data, status } = useAsyncData(
    () => 'public-holidays-' + territory.value,
    () => territory.value === 'off'
      ? Promise.resolve({} as Record<string, string>)
      : $fetch<Record<string, string>>('/api/public-holidays', { query: { territory: territory.value } }),
    { server: false, default: (): Record<string, string> => ({}) }
  )
  function forDay(date: Date): AgendaHoliday {
    const noon = new Date(date)
    noon.setHours(12, 0, 0, 0)
    return { vacation: holidayAt(noon, school.holidays.value)?.name, publicHoliday: data.value[dateKey(date)] }
  }
  return { ...school, selection, automaticTerritory, publicStatus: status, forDay }
}

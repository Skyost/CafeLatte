import { holidayZones, type HolidayZone, type SchoolHoliday } from '#shared/school-holidays'

const preference = 'cafe-latte.holiday-zone'
const loaded = new Map<HolidayZone, Promise<SchoolHoliday[]>>()

/** The school zone remembered on this browser and its holidays, read through the notebook's server. */
export function useSchoolHolidays() {
  const zone = useState<HolidayZone | ''>('holiday-zone', () => '')
  const holidays = shallowRef<SchoolHoliday[]>([])
  const status = ref<'idle' | 'loading' | 'ready' | 'error'>('idle')
  onMounted(() => {
    try {
      const stored = localStorage.getItem(preference)
      if (holidayZones.includes(stored as HolidayZone)) zone.value = stored as HolidayZone
    }
    catch { /* Without storage, the zone is asked again next time. */ }
  })
  watch(zone, (value) => {
    try {
      if (value) localStorage.setItem(preference, value)
      else localStorage.removeItem(preference)
    }
    catch { /* The choice still applies to this form. */ }
  })
  watch(zone, async (value, _, onCleanup) => {
    let current = true
    onCleanup(() => {
      current = false
    })
    holidays.value = []
    if (!value) {
      status.value = 'idle'
      return
    }
    status.value = 'loading'
    let request = loaded.get(value)
    if (!request) {
      request = $fetch<{ holidays: SchoolHoliday[] }>('/api/holidays', { query: { zone: value } }).then(r => r.holidays)
      loaded.set(value, request)
      request.catch(() => loaded.delete(value))
    }
    try {
      const result = await request
      if (current) {
        holidays.value = result
        status.value = 'ready'
      }
    }
    catch {
      if (current) status.value = 'error'
    }
  }, { immediate: true })
  return { zone, zones: holidayZones, holidays, status }
}

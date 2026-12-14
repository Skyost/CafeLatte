import { holidayZones, type HolidayZone, type SchoolHoliday } from '#shared/school-holidays'

const preference = 'cafe-latte.holiday-zone'
const loaded = new Map<HolidayZone, Promise<SchoolHoliday[]>>()

/** School zone shared by account preferences, the agenda and recurring entries on this browser. */
export function useHolidayZone() {
  const zone = useState<HolidayZone | ''>('holiday-zone', () => '')
  onMounted(() => {
    try {
      const stored = localStorage.getItem(preference)
      if (holidayZones.includes(stored as HolidayZone)) {
        zone.value = stored as HolidayZone
      }
    }
    catch { /* Without storage, the zone is asked again next time. */ }
  })
  return computed({
    get: () => zone.value,
    set(value: HolidayZone | '') {
      zone.value = value
      try {
        if (value) {
          localStorage.setItem(preference, value)
        }
        else {
          localStorage.removeItem(preference)
        }
      }
      catch { /* The choice still applies for this session. */ }
    }
  })
}

/** Load the selected zone's holidays when a calendar or a recurrence editor needs them. */
export function useSchoolHolidays(loadDates: MaybeRef<boolean> = true) {
  const zone = useHolidayZone()
  const holidays = shallowRef<SchoolHoliday[]>([])
  const status = ref<'idle' | 'loading' | 'ready' | 'error'>('idle')
  watch(() => unref(loadDates) ? zone.value : '', async (value, _, onCleanup) => {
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
      if (current) {
        status.value = 'error'
      }
    }
  }, { immediate: true })
  return { zone, zones: holidayZones, holidays, status }
}

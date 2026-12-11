import { holidayZones } from '@cafe-latte/shared/calendar'

export { holidayZones }
/** School calendar selection. Its spelling is shared with the mobile app and the ministry dataset. */
export type HolidayZone = (typeof holidayZones)[number]

/** A period without lessons. Classes stop at `start` and resume at `end`, both ISO instants. */
export interface SchoolHoliday {
  /** Ministry label shown on the calendar. */
  name: string
  /** First instant included in the break. */
  start: string
  /** First instant back in class, excluded from the break. */
  end: string
}

/** Public dataset of school calendars, read by the server and by the mobile application. */
const holidaySource = 'https://data.education.gouv.fr/api/explore/v2.1/catalog/datasets/fr-en-calendrier-scolaire/records'

/** Address of the ministry's records for one zone, from the school year in progress onwards. */
export function holidayQuery(zone: HolidayZone, now = new Date()) {
  const from = new Date(now.getTime() - 400 * 86_400_000).toISOString().slice(0, 10)
  const url = new URL(holidaySource)
  url.searchParams.set('select', 'description,start_date,end_date,population')
  // Each period is listed once per académie. Grouping keeps the answer within the limit.
  url.searchParams.set('group_by', 'description,start_date,end_date,population')
  url.searchParams.set('where', `zones="${zone}" and end_date >= date'${from}'`)
  url.searchParams.set('order_by', 'start_date')
  url.searchParams.set('limit', '100')
  return url.href
}

/**
 * Keep the periods that concern pupils, once each. The dataset repeats every period for each
 * académie and lists teachers' dates separately.
 */
export function readHolidays(records: unknown): SchoolHoliday[] {
  if (!Array.isArray(records)) {
    return []
  }
  const periods = new Map<string, SchoolHoliday>()
  for (const record of records) {
    const { description, start_date: start, end_date: end, population } = record ?? {}
    if (typeof description !== 'string' || typeof start !== 'string' || typeof end !== 'string') {
      continue
    }
    if (typeof population === 'string' && population.startsWith('Enseignants')) {
      continue
    }
    const from = Date.parse(start), to = Date.parse(end)
    if (!(to > from)) {
      continue
    }
    const holiday = { name: description.trim(), start: new Date(from).toISOString(), end: new Date(to).toISOString() }
    periods.set(holiday.start + holiday.end, holiday)
  }
  return [...periods.values()].sort((a, b) => a.start.localeCompare(b.start))
}

/** Holiday during which a lesson starting at this instant would fall, if any. */
export function holidayAt(instant: Date | string, holidays: SchoolHoliday[]) {
  const time = new Date(instant).getTime()
  return holidays.find(holiday => time >= Date.parse(holiday.start) && time < Date.parse(holiday.end))
}

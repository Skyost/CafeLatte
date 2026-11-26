import { holidayQuery, holidayZones, readHolidays, type HolidayZone } from '../../shared/school-holidays'

// Public calendar data: the same answer for everyone, refreshed once a day.
const holidays = defineCachedFunction(async (zone: HolidayZone) => {
  const response = await fetch(holidayQuery(zone), { signal: AbortSignal.timeout(8000), redirect: 'error' })
  if (!response.ok) throw Error('Calendar unavailable')
  const body = JSON.parse(await limitedText(response.body, 1_000_000))
  return readHolidays(body.results)
}, { maxAge: 86_400, name: 'school-holiday-periods', getKey: (zone: string) => zone })

export default defineEventHandler(async (event) => {
  const zone = getQuery(event).zone
  if (typeof zone !== 'string' || !holidayZones.includes(zone as HolidayZone))
    problem(400, 'Zone de vacances inconnue.')
  try {
    return { holidays: await holidays(zone as HolidayZone) }
  }
  catch {
    problem(503, 'Le calendrier des vacances scolaires est momentanément indisponible.')
  }
})

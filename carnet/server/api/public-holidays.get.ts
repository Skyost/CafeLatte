import { publicHolidayTerritories, type HolidayTerritory } from '../../shared/public-holidays'

/** Official civil dates across years, cached per territory independently of the school calendar. */
const dates = defineCachedFunction(async (territory: HolidayTerritory) => {
  const response = await fetch(`https://calendrier.api.gouv.fr/jours-feries/${territory}.json`, {
    redirect: 'error', signal: AbortSignal.timeout(8000)
  })
  if (!response.ok) {
    throw Error('Public holidays unavailable')
  }
  const records = JSON.parse(await limitedText(response.body, 100_000))
  return Object.fromEntries(Object.entries(records).filter(([day, label]) => /^\d{4}-\d{2}-\d{2}$/.test(day) && typeof label === 'string'))
}, { maxAge: 86_400, name: 'public-holidays', getKey: (territory: string) => territory })

/**
 * Return a map of civil dates (YYYY-MM-DD) to holiday names for one territory. This calendar is
 * cached independently of school breaks.
 */
export default defineEventHandler(async (event) => {
  const territory = getQuery(event).territory
  if (typeof territory !== 'string' || !Object.hasOwn(publicHolidayTerritories, territory)) {
    problem(400, 'Territoire inconnu.')
  }
  try {
    return await dates(territory as HolidayTerritory)
  }
  catch {
    problem(503, 'Le calendrier des jours fériés est momentanément indisponible.')
  }
})

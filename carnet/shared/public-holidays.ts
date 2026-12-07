import { publicHolidayTerritories } from '@cafe-latte/shared/calendar'

export { publicHolidayTerritories }
/**
 * Government calendar key stored by the notebook. The territory identifies which civil holidays
 * apply.
 */
export type HolidayTerritory = keyof typeof publicHolidayTerritories

/** Use the local public holidays for an overseas school zone unless the teacher chooses otherwise. */
export function territoryForZone(zone: string): HolidayTerritory {
  return (Object.keys(publicHolidayTerritories) as HolidayTerritory[]).find(key => publicHolidayTerritories[key] === zone) ?? 'metropole'
}

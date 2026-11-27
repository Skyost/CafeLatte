/** Territories covered by the French government's public holiday calendar. */
export const publicHolidayTerritories = {
  'metropole': 'Métropole',
  'alsace-moselle': 'Alsace-Moselle',
  'guadeloupe': 'Guadeloupe',
  'guyane': 'Guyane',
  'martinique': 'Martinique',
  'mayotte': 'Mayotte',
  'nouvelle-caledonie': 'Nouvelle Calédonie',
  'polynesie-francaise': 'Polynésie',
  'la-reunion': 'Réunion',
  'saint-barthelemy': 'Saint-Barthélemy',
  'saint-martin': 'Saint-Martin',
  'saint-pierre-et-miquelon': 'Saint Pierre et Miquelon',
  'wallis-et-futuna': 'Wallis et Futuna'
} as const

export type HolidayTerritory = keyof typeof publicHolidayTerritories

/** Use the local public holidays for an overseas school zone unless the teacher chooses otherwise. */
export function territoryForZone(zone: string): HolidayTerritory {
  return (Object.keys(publicHolidayTerritories) as HolidayTerritory[]).find(key => publicHolidayTerritories[key] === zone) ?? 'metropole'
}

/**
 * Source of truth for school-calendar selections on the web and in generated
 * Dart data. These strings are also ministry query values. Preserve the dataset
 * spelling when changing a display label elsewhere.
 */
export const holidayZones = [
  'Zone A', 'Zone B', 'Zone C', 'Corse', 'Guadeloupe', 'Guyane', 'Martinique', 'Mayotte',
  'Nouvelle Calédonie', 'Polynésie', 'Réunion', 'Saint Pierre et Miquelon', 'Wallis et Futuna'
] as const

/**
 * Government calendar slugs mapped to their French display labels. Clients
 * store the slug as a preference and use it to request the territory’s civil dates.
 */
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

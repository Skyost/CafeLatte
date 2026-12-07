/** Public names and destinations shared by the notebook and its illustrative navigation. */
export const sectionNames = {
  agenda: 'Agenda',
  courses: 'Mes séances',
  notes: 'Pense-bête',
  board: 'Écran de classe',
  links: 'Mes liens',
  pronote: 'PRONOTE',
  account: 'Mon compte'
} as const
export type Section = keyof typeof sectionNames
export const sectionPaths: Record<Section, string> = {
  agenda: '/carnet',
  courses: '/carnet/seances',
  notes: '/carnet/notes',
  board: '/carnet/ecran',
  links: '/carnet/liens',
  pronote: '/carnet/pronote',
  account: '/carnet/compte'
}

export const kindNames = {
  course: 'Fiche de séance',
  courseLevel: 'Niveau',
  courseChapter: 'Chapitre',
  courseClass: 'Classe',
  lessonVisibility: 'Règle de masquage',
  link: 'Lien',
  lesson: 'Cours',
  meeting: 'Événement',
  council: 'Événement',
  task: 'Tâche',
  note: 'Note',
  board: 'Écran de classe'
} as const

/** Independent annotations for a date that can be both a school break and a public holiday. */
export interface AgendaHoliday {
  vacation?: string
  publicHoliday?: string
}

/** Full holiday description for a day heading, tooltip or accessible name. */
export function agendaHolidayLabel({ vacation, publicHoliday }: AgendaHoliday) {
  return [vacation, publicHoliday && 'Jour férié · ' + publicHoliday].filter(Boolean).join(' — ')
}

/** Display fields for a scheduled entry. The notebook may keep its editable item alongside them. */
export interface AgendaEntry {
  id: string
  start: string
  end?: string
  kind: keyof typeof kindNames
  title: string
  group?: string
  location?: string
  school?: string
  category?: string
  notice?: string
  cancelled?: boolean
  hidden?: boolean
  lessonTitle?: string
  summary?: string
  /** The lesson has content of its own, as opposed to a bare timetable slot. */
  filled?: boolean
  work?: { text: string, due?: string }[]
}

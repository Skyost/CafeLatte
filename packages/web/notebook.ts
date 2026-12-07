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
/** Stable navigation key shared by the live notebook and the website preview. */
export type Section = keyof typeof sectionNames
/** Routes within the notebook origin. The agenda is the index route for the carnet. */
export const sectionPaths: Record<Section, string> = {
  agenda: '/carnet',
  courses: '/carnet/seances',
  notes: '/carnet/notes',
  board: '/carnet/ecran',
  links: '/carnet/liens',
  pronote: '/carnet/pronote',
  account: '/carnet/compte'
}

/** Fallback French labels used when an entry has no more specific lesson category. */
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
  /** School-break name for the selected zone on this civil day. */
  vacation?: string
  /** Public holiday name for the selected territory on the same day. */
  publicHoliday?: string
}

/**
 * Compose the break and public-holiday names in display order for a day heading.
 * @returns An empty string for an ordinary day. When both apply, both names are retained.
 */
export function agendaHolidayLabel({ vacation, publicHoliday }: AgendaHoliday) {
  return [vacation, publicHoliday && 'Jour férié · ' + publicHoliday].filter(Boolean).join(' — ')
}

/**
 * Display data consumed by the shared day timeline. The carnet projects its
 * editable records into this shape. The website preview can supply ordinary
 * entries without a session, persistence, or PRONOTE identifiers.
 */
export interface AgendaEntry {
  /** Stable row key within the agenda. The notebook uses the same ID to open the editor. */
  id: string
  /** Start timestamp, interpreted in the browser’s local timezone for display. */
  start: string
  /** Optional end timestamp. Omit for an entry with only a starting time. */
  end?: string
  /** Selects the fallback label, icon and row styling. */
  kind: keyof typeof kindNames
  /** Timetable or event title shown even when the journal has no content. */
  title: string
  /** Class or teaching group, displayed alongside the location. */
  group?: string
  /** Room or meeting place as shown to the teacher. */
  location?: string
  /** School display name when the view distinguishes establishments. */
  school?: string
  /** Display label overriding the generic kind, such as a PRONOTE content type. */
  category?: string
  /** Timetable status text, including changes that do not cancel the lesson. */
  notice?: string
  /** Apply the cancelled appearance even when the notice uses school-specific wording. */
  cancelled?: boolean
  /** Mark an entry displayed while the teacher is inspecting hidden lessons. */
  hidden?: boolean
  /** Heading of the journal content, displayed below the timetable title. */
  lessonTitle?: string
  /** Plain text excerpt of the journal content. */
  summary?: string
  /** The lesson has content of its own, as opposed to a bare timetable slot. */
  filled?: boolean
  /** Homework lines in display order, as prepared by the caller. */
  work?: {
    /** Instruction displayed to the teacher. */
    text: string
    /** Date label ready to follow “pour le” in the timeline. */
    due?: string
  }[]
}

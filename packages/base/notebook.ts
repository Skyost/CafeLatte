/** Public names and destinations shared by the notebook and its illustrative navigation. */
export const sectionNames = {
  agenda: 'Agenda',
  notes: 'Pense-bête',
  board: 'Écran de classe',
  links: 'Mes liens',
  pronote: 'PRONOTE',
  account: 'Mon compte'
} as const
export type Section = keyof typeof sectionNames
export const sectionPaths: Record<Section, string> = {
  agenda: '/carnet',
  notes: '/carnet/notes',
  board: '/carnet/ecran',
  links: '/carnet/liens',
  pronote: '/carnet/pronote',
  account: '/carnet/compte'
}

export const kindNames = {
  lessonVisibility: 'Règle de masquage',
  link: 'Lien',
  lesson: 'Cours',
  meeting: 'Événement',
  council: 'Événement',
  task: 'Tâche',
  note: 'Note',
  board: 'Écran de classe'
} as const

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
  work?: { text: string, due?: string }[]
}

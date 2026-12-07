import type { TextOp } from './lesson-document.ts'

/** Plain-text view of the two independently synchronized journal sections. */
export interface JournalText {
  /** Content of the lesson as plain text. */
  content: string
  /** Work assigned to the class as plain text. */
  homework: string
}
/** Snapshots and versions used to show and resolve a conflicting edit. */
export interface JournalConflict {
  /** Notebook lesson whose journal diverged. */
  itemId: string
  /** Local item revision seen when the conflict was read. */
  revision: number
  /** Provider observation used to reject an obsolete resolution. */
  remoteVersion: string
  /** Teacher's notebook version at the time of the conflict. */
  local: JournalText
  /** Most recently observed provider text. */
  remote: JournalText
}
/** Extract the two plain-text fields, normalizing missing values to empty strings. */
export function journalText(data: {
  content?: string
  homework?: string
}): JournalText {
  return { content: data.content || '', homework: data.homework || '' }
}
/** Sections that can be tracked and reconciled independently. */
export const journalFields = ['content', 'homework'] as const
/** The section selected for synchronization or publication. */
export type JournalField = (typeof journalFields)[number]

/** One differing property, using editor operations when typography matters. */
export interface JournalDifference {
  /** Display label identifying the property that differs between snapshots. */
  label: string
  /** Value from the notebook. Rich text keeps its formatting operations. */
  local: string | TextOp[]
  /** Corresponding value from the stored provider observation. */
  remote: string | TextOp[]
}

/** The stored versions actually displayed when a teacher chooses which one to keep. */
export interface JournalComparison extends Pick<JournalConflict, 'itemId' | 'revision' | 'remoteVersion'> {
  /** Comparisons grouped by lesson content or homework. Each section carries its own conflict flag. */
  sections: {
    field: JournalField
    conflict: boolean
    differences: JournalDifference[]
  }[]
}

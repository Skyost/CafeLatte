import type { LessonAttachment } from './lesson-document.ts'

/** Metadata exposed by the professor's attachment picker for this particular lesson. */
export interface LibraryResource {
  /** Reference accepted directly by content and homework editors. */
  attachment: LessonAttachment & { libraryId: string }
  /** Last use in the teacher catalogue, as a calendar date. */
  date?: string
  /** Used with the current lesson’s class or group. */
  sameClass: boolean
  /** Used for the current subject. */
  sameSubject: boolean
  /** Originates from a teaching progression. */
  progression: boolean
}

/** Only the resources offered by this teacher's catalogue and attached to the requested lesson. */
export interface LessonLibrary {
  /** All reusable files and links returned for this lesson. */
  resources: LibraryResource[]
  /** Subset already referenced by this lesson, for resolving older imports. */
  attached: LessonAttachment[]
}

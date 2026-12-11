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
  /** Whether the linked account may manage this resource from the current lesson. */
  manageable?: boolean
  /** Originates from a teaching progression. */
  progression: boolean
}

/** Only the resources offered by this teacher's catalogue and attached to the requested lesson. */
export interface LessonLibrary {
  /** All reusable files and links returned for this lesson. */
  resources: LibraryResource[]
  /** Warning text returned by the provider on a previous delete attempt and accepted by the teacher. */
  confirmation?: string
  /** Subset already referenced by this lesson, for resolving older imports. */
  attached: LessonAttachment[]
}

/** Compare the resource the teacher saw with the one currently on the server. */
export interface LibraryEdit {
  /** Rename or remove the selected resource in the teacher’s PRONOTE catalogue. */
  operation: 'rename' | 'delete'
  /** Reference returned by the catalogue, including its library ID. */
  file: LibraryResource['attachment']
  /** Requested resource label for a rename. */
  name?: string
  confirmation?: string
}

/** Read or edit the catalogue shared by the pickers of one open lesson. */
export type LibraryAccess = (edit?: LibraryEdit) => Promise<LessonLibrary>

/** Preserve an existing filename extension when editing its display name. */
export function libraryExtension(file: LessonAttachment) {
  const dot = file.label.lastIndexOf('.')
  return file.providerName && dot > 0 && dot < file.label.length - 1 ? file.label.slice(dot) : ''
}

/** Update only references to this identity, including unambiguous older imports. */
export function updateDraftReferences(files: LessonAttachment[], edit: LibraryEdit, previouslyAttached: LessonAttachment[]) {
  const legacy = previouslyAttached.filter(a => a.providerName === edit.file.providerName && a.url === edit.file.url && a.label === edit.file.label)
  const legacyIdentified = legacy.length === 1 && legacy[0]?.libraryId === edit.file.libraryId
  for (let i = files.length - 1; i >= 0; i--) {
    const file = files[i]!
    const matches = file.libraryId
      ? file.libraryId === edit.file.libraryId
      : legacyIdentified && file.label === edit.file.label && file.providerName === edit.file.providerName && file.url === edit.file.url
    if (!matches) {
      continue
    }
    if (edit.operation === 'delete') {
      files.splice(i, 1)
    }
    else {
      files[i] = { ...edit.file, label: edit.name!, ...(edit.file.providerName && { providerName: edit.name! }) }
    }
  }
}

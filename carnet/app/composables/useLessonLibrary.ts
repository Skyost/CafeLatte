import { type LessonLibrary, type LibraryEdit, updateDraftReferences } from '#shared/document-library'
import type { LessonAttachment } from '#shared/lesson-document'

/**
 * PRONOTE library of one lesson. The content and homework pickers share a single on-demand read,
 * and a rename or deletion also updates the matching documents of the open draft.
 *
 * Returns undefined when the lesson is not linked to a school in the account.
 */
export function useLessonLibrary(itemId: string | undefined, linked: boolean, draftFiles: () => LessonAttachment[][], trackTransfer: (started: boolean) => void) {
  const { notebookSession, accountRequest } = useWorkspace()
  if (!itemId || !linked) {
    return undefined
  }
  let request: Promise<LessonLibrary> | undefined
  const read = () => accountRequest<LessonLibrary>('integrations/teacher', 'POST', { action: 'library', itemId })
  async function change(edit: LibraryEdit) {
    trackTransfer(true)
    try {
      const { check } = notebookSession()
      const before = await load()
      check()
      const library = await accountRequest<LessonLibrary>('integrations/teacher', 'POST', { action: 'library', itemId, edit })
      check()
      if (!library.confirmation) {
        for (const files of draftFiles()) {
          updateDraftReferences(files, edit, before.attached)
        }
        request = Promise.resolve(library)
      }
      return library
    }
    catch (error) {
      request = undefined
      throw error
    }
    finally { trackTransfer(false) }
  }
  function load(edit?: LibraryEdit): Promise<LessonLibrary> {
    if (edit) {
      return change(edit)
    }
    request ??= read().catch((error: unknown) => {
      request = undefined
      throw error
    })
    return request
  }
  return load
}

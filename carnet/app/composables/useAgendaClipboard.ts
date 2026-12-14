import type { LessonLibrary } from '#shared/document-library'
import { journalIsReadOnly } from '#shared/teacher-journal'
import { timetableTitle } from '#shared/planner'
import { selectedCategory } from '#shared/course-library'
import type { ItemData, PlannerItem } from '~/composables/useWorkspace'
import { clearEventClipboard, copiedEvent, copyEvent } from '~/utils/event-clipboard'
import { eventContent, pastedEntry } from '~/utils/event-content'
import { downloadPastedDocuments, storePastedFiles } from '~/utils/lesson-files'

/** Outcome of a clipboard command, shown as a notice. */
export interface ClipboardResult {
  message: string
  severity: 'success' | 'info'
  /** Put the entry back as it was before the paste. */
  undo?: () => Promise<unknown>
}

/**
 * Copy and paste saved entries straight from the agenda, without opening them. The copy uses the
 * version saved in the notebook; the internal clipboard never touches the system one.
 */
export function useAgendaClipboard() {
  const { mode, save, accountRequest, notebookSession } = useWorkspace()

  async function copy(item: PlannerItem): Promise<ClipboardResult | undefined> {
    const { check } = notebookSession()
    // Copy each block with the type its editor shows, pending drafts and PRONOTE's types included.
    const { data } = item
    const typed: ItemData = {
      ...data,
      plannedCategory: selectedCategory(data, 0, data.contentId, data.plannedCategory),
      additionalContents: data.additionalContents?.map((block, i) => ({
        ...block, plannedCategory: selectedCategory(data, i + 1, block.id, block.plannedCategory)
      }))
    }
    let content = eventContent(typed, [], item.id)
    if (content.omitted && mode.value === 'account' && item.data.schoolId) {
      // Older calendar imports kept only the document name. Resolve it against this lesson's library.
      const library = await accountRequest<LessonLibrary>('integrations/teacher', 'POST', { action: 'library', itemId: item.id })
        .catch(() => undefined)
      check()
      content = eventContent(typed, library?.attached, item.id)
    }
    if (!content.notes) {
      return {
        message: content.omitted ? 'Aucun document réutilisable dans la bibliothèque PRONOTE.' : 'Aucun contenu à copier.',
        severity: 'info'
      }
    }
    clearEventClipboard()
    if (!await copyEvent(content, Promise.resolve(new Map()))) {
      return
    }
    return {
      message: content.omitted
        ? 'Contenu copié. Certains documents PRONOTE n’ont pas pu être identifiés et ont été omis.'
        : 'Contenu de « ' + (content.source || item.data.title) + ' » copié.',
      severity: content.omitted ? 'info' : 'success'
    }
  }

  /**
   * Paste the last copy after the saved contents and homework, or in their place.
   *
   * @param progress - Shows each PRONOTE document being downloaded for the destination.
   * @throws If nothing is copied, the journal is locked, documents would change school or the save fails.
   */
  async function paste(item: PlannerItem, replace: boolean, progress?: (text: string) => void): Promise<ClipboardResult> {
    const copied = copiedEvent.value
    if (!copied) {
      throw new Error('Copiez d’abord le contenu d’un événement.')
    }
    if (item.data.kind === 'lesson' && journalIsReadOnly(item.data.journalAccess)) {
      throw new Error('La saisie est indisponible dans PRONOTE pour ce créneau.')
    }
    const { check } = notebookSession()
    // PRONOTE documents that the destination cannot reference travel as links or notebook files.
    const { content, files } = item.data.kind === 'lesson' && mode.value === 'account'
      ? await downloadPastedDocuments(copied.content, item.data.schoolId, accountRequest, progress)
      : { content: copied.content, files: new Map<string, Blob>() }
    check()
    const data = pastedEntry(item.data, content, replace)
    await storePastedFiles(new Map([...copied.files, ...files]), mode.value === 'local', accountRequest)
    check()
    const stored = await save(data, item.id, item.revision)
    const target = [timetableTitle(item.data), item.data.group].filter(Boolean).join(' · ')
    return {
      message: (replace ? 'Contenu remplacé dans « ' : 'Contenu collé dans « ') + target + ' ».',
      severity: 'success',
      undo: () => save(item.data, stored.id, stored.revision)
    }
  }
  return { copy, paste }
}

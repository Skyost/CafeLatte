import { computed, ref, type ComputedRef, type Ref } from 'vue'
import type { Assignment } from '#shared/assignments'
import type { LessonLibrary } from '#shared/document-library'
import type { LessonAttachment, TextOp } from '#shared/lesson-document'
import { archiveFiles } from '#shared/notebook-archive'
import type { ItemData } from '~/composables/useWorkspace'
import type { useLessonBlocks } from '~/composables/useLessonBlocks'
import { clearEventClipboard, copiedEvent, copyEvent } from '~/utils/event-clipboard'
import { eventContent, portableToSchool } from '~/utils/event-content'
import { copiedDraftFiles, downloadPastedDocuments, pasteDraftFiles } from '~/utils/lesson-files'
import { errorText } from '~/utils/planner'

/** Everything of the open form that a copy reads or a paste changes. */
export type ClipboardForm = {
  original: ComputedRef<Partial<ItemData>>
  kind: Ref<ItemData['kind']>
  title: Ref<string>
  lessonTitle: Ref<string>
  content: Ref<string>
  contentOps: Ref<TextOp[]>
  attachments: Ref<LessonAttachment[]>
  assignments: Ref<(Assignment & { attachments: LessonAttachment[] })[]>
  blocks: ReturnType<typeof useLessonBlocks>
  readOnly: Ref<boolean>
  /** Draft whose files travel with the copy. */
  draftId: string
  /** Saved entry being edited, which can serve its PRONOTE documents to a paste elsewhere. */
  itemId?: string
  filePrefix?: string
  loadLibrary?: () => Promise<LessonLibrary>
  /** Whether the form is busy saving or transferring files. */
  busy: () => boolean
  trackTransfer: (started: boolean) => void
}

/**
 * Copy the visible draft of an event, including formatted blocks, documents and homework, and paste
 * a copy or a course into it. Publishing remains an explicit teacher action.
 */
export function useEntryClipboard(form: ClipboardForm) {
  const { notebookSession, mode, accountRequest } = useWorkspace()
  const { original, kind, title, lessonTitle, content, contentOps, attachments, assignments, blocks, readOnly, trackTransfer } = form
  const notice = ref('')
  const disabled = computed(form.busy)

  async function copy() {
    if (disabled.value) {
      return
    }
    // Use the visible selection, including unsaved edits. A combined legacy body may have several distinct types.
    const rows = blocks.contentRows.value.map(({ block, categories }) => {
      const types = new Set(categories.map(category => category.selected))
      return { ...block, plannedCategory: types.size === 1 ? categories[0]?.selected || undefined : undefined }
    })
    const entry = {
      kind: kind.value,
      schoolId: original.value.schoolId,
      plannedCategory: rows[0]?.plannedCategory,
      title: title.value,
      lessonTitle: kind.value === 'lesson' ? lessonTitle.value : '',
      content: content.value,
      contentOps: contentOps.value,
      attachments: attachments.value,
      additionalContents: rows.slice(1),
      assignments: assignments.value
    }
    clearEventClipboard()
    trackTransfer(true)
    try {
      const { check } = notebookSession()
      let snapshot = eventContent(entry, [], form.itemId)
      if (snapshot.omitted && form.loadLibrary) {
        // Old calendar imports kept only the name. Resolve it against this lesson's own documents.
        const library = await form.loadLibrary().catch(() => undefined)
        check()
        snapshot = eventContent(entry, library?.attached, form.itemId)
      }
      if (!snapshot.notes) {
        notice.value = snapshot.omitted ? 'Aucun document réutilisable dans la bibliothèque PRONOTE.' : 'Aucun contenu à copier.'
        return
      }
      const files = copiedDraftFiles(form.filePrefix, archiveFiles([{ id: form.draftId, data: entry }]))
      const copied = await copyEvent(snapshot, files)
      check()
      if (!copied) {
        return
      }
      notice.value = snapshot.omitted
        ? 'Contenu copié. Certains documents PRONOTE n’ont pas pu être identifiés et ont été omis.'
        : 'Contenu copié. Vous pouvez le coller dans un autre événement.'
      if (blocks.contentRows.value.some(row => new Set(row.categories.map(c => c.selected)).size > 1)) {
        notice.value += ' Le texte groupé a été copié sans type, car PRONOTE lui en associe plusieurs.'
      }
      return true
    }
    catch (issue) { notice.value = errorText(issue) }
    finally { trackTransfer(false) }
  }

  /** Apply a copy, or the content of a course, to the open draft. */
  async function paste(replace = false, course?: ItemData) {
    if ((!course && !copiedEvent.value) || disabled.value || (kind.value === 'lesson' && readOnly.value)) {
      return
    }
    trackTransfer(true)
    try {
      const { check } = notebookSession()
      const clip = course ? { content: eventContent({ ...course, kind: 'lesson' }), files: new Map<string, Blob>() } : copiedEvent.value
      check()
      if (!clip) {
        return
      }
      // PRONOTE documents that this lesson cannot reference travel as links or notebook files.
      const { content: snapshot, files } = kind.value === 'lesson' && mode.value === 'account'
        ? await downloadPastedDocuments(clip.content, original.value.schoolId, accountRequest, text => notice.value = text)
        : { content: structuredClone(clip.content), files: new Map<string, Blob>() }
      check()
      if (kind.value === 'lesson') {
        portableToSchool(snapshot, original.value.schoolId)
        const pasted = new Map([...clip.files, ...files])
        if (form.filePrefix && pasted.size) {
          await pasteDraftFiles(form.filePrefix, pasted)
        }
        check()
        if (replace || (blocks.empty.value && snapshot.blocks.length)) {
          blocks.replaceBlocks(snapshot.blocks)
        }
        else {
          blocks.appendBlocks(snapshot.blocks)
        }
        const work = snapshot.assignments.map(row => ({ ...row, attachments: row.attachments || [] }))
        if (replace) {
          assignments.value = work
        }
        else {
          assignments.value.push(...work)
        }
      }
      else {
        content.value = replace ? snapshot.notes : [content.value, snapshot.notes].filter(Boolean).join('\n\n')
      }
      notice.value = replace ? 'Contenu remplacé dans le brouillon.' : 'Contenu ajouté au brouillon.'
      return true
    }
    catch (issue) { notice.value = errorText(issue) }
    finally { trackTransfer(false) }
  }
  return { notice, disabled, copy, paste }
}

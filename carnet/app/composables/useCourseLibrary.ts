import { classKey, collectCourse, matchingCourse, importedCourseId, levelRows, libraryKinds } from '#shared/course-library'
import type { PlannerItem } from '#shared/planner'
import { addLessonFile, readLessonFile, readPronoteDocument, saveBlob } from '~/utils/lesson-files'
import { createArchive, readArchive } from '~/utils/notebook-archive'

/** Course files use the same offline store, sync and portable archive as agenda documents. */
export function useCourseLibrary() {
  const { items, notebookSession, accountRequest, save, linkCourse, adoptItem, restoreNotebook } = useWorkspace()
  async function importLesson(lesson: PlannerItem) {
    const { local, check } = notebookSession()
    const id = await importedCourseId(lesson.id)
    check()
    let source = items.value.find(row => row.id === lesson.id)
    if (!source || source.data.kind !== 'lesson') throw Error('Cette séance a été retirée de l’agenda.')
    const existing = items.value.find(row => row.data.kind === 'course' && row.id === (source!.data.courseId || id))
    if (existing) {
      if (!source.data.courseId) await linkCourse(source, existing.id)
      return existing
    }
    if (!local && source.data.schoolId) {
      const result = await accountRequest<{ item?: PlannerItem }>('integrations/teacher', 'POST', { action: 'read', itemId: source.id, preferCalendar: true })
      check()
      if (result.item) {
        adoptItem(result.item)
        source = result.item
      }
    }
    const key = classKey(source.data)
    const level = items.value.find(row => row.data.kind === 'courseClass' && classKey(row.data) === key)
    const data = await collectCourse(source.data, level?.data.levelId, async (attachment) => {
      check()
      if (local) throw Error('Ce document est hébergé dans PRONOTE. Importez la séance depuis le carnet relié à votre établissement.')
      const file = await readPronoteDocument(attachment, lesson.id, accountRequest)
      check()
      if (typeof file === 'string') return { label: attachment.label, url: file }
      const stored = await addLessonFile(file, false, accountRequest)
      return { label: attachment.label, fileId: stored.fileId }
    })
    check()
    const course = items.value.find(row => row.id === id && row.data.kind === 'course') ?? matchingCourse(items.value, data) ?? await save(data, id)
    check()
    await linkCourse(source, course.id)
    return course
  }
  async function exportLevel(levelId?: string) {
    const { local, check } = notebookSession()
    const archive = await createArchive(levelRows(items.value, levelId), (id) => {
      check()
      return readLessonFile(id, local, accountRequest)
    })
    check()
    saveBlob(archive, 'cafe-latte-seances-' + (items.value.find(i => i.id === levelId)?.data.title || 'bibliotheque') + '.json')
  }
  async function importArchive(file: File) {
    const { check } = notebookSession()
    const archive = await readArchive(file)
    check()
    if (archive.items.some(row => !libraryKinds.includes(row.data.kind))) throw Error('Choisissez un export de Mes séances. Les sauvegardes complètes se restaurent dans Mon compte.')
    return (await restoreNotebook(archive)).restored
  }
  return { importLesson, exportLevel, importArchive }
}

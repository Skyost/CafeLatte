import { database } from '#platform'
import { journalIsReadOnly } from '../../../shared/teacher-journal'
import { hasPronoteTimetable, type ItemData, timetableFields, validateItem } from '../../../shared/planner'

/**
 * Write an entry against its base revision. Upload referenced notebook files
 * first. School-owned timetable fields and locked journal content retain their
 * server values. The response carries the committed revision for the next edit.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  const id = getRouterParam(event, 'id') || ''
  if (!/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(id)) {
    problem(400, 'Identifiant de fiche invalide.')
  }
  const body = event.context.input
  if (
    !body
    || !Number.isSafeInteger(body.baseRevision)
    || body.baseRevision < 0
    || typeof body.deleted !== 'boolean'
  ) {
    problem(400, 'Révision de fiche invalide.')
  }
  if (!body.deleted) {
    await requireSubscription(event, email)
  }
  const db = await database(event)
  let annuallyCleared = false
  if (body.data && typeof body.data === 'object') {
    const [row] = await db.rows<{ data: string, deleted: number }>('SELECT data,deleted FROM items WHERE email=? AND id=?', email, id)
    const original: ItemData | undefined = row && JSON.parse(row.data)
    annuallyCleared = row?.deleted === 1 && original?.annualReset === true
    delete body.data.schoolId
    delete body.data.schoolPortal
    delete body.data.journalRefreshNeeded
    delete body.data.nativeJournalBlank
    delete body.data.annualReset
    delete body.data.hiddenByAbsence
    if (original && hasPronoteTimetable(original)) {
      const protectedKeys: string[] = [
        ...timetableFields, 'kind', 'schoolId', 'schoolPortal', 'teacherSubject', 'fromFeed',
        'sourceId', 'nativeJournalRead', 'sourceSnapshot', 'sourceStatus', 'sourceStatusLabel', 'sourceCalendarKind', 'journalAccess',
        'journalPublication', 'journalRefreshNeeded', 'nativeJournalBlank'
      ]
      if (journalIsReadOnly(original.journalAccess)) {
        protectedKeys.push(
          'lessonTitle', 'lessonCategories', 'categoryOptions', 'categoryDrafts', 'plannedCategory', 'content',
          'contentOps', 'additionalContents', 'contentId', 'assignments', 'homework', 'attachments', 'publicationDate', 'publicationMode'
        )
      }
      for (const key of protectedKeys) {
        if (original[key] === undefined) {
          Reflect.deleteProperty(body.data, key)
        }
        else {
          body.data[key] = original[key]
        }
      }
      // Older clients cached an empty journal lookup as a permission.
      if (body.data.journalAccess === 'unavailable') {
        delete body.data.journalAccess
      }
    }
  }
  const message = validateItem(body.data)
  if (message) {
    problem(400, message)
  }
  if (!body.deleted && !annuallyCleared && (body.data.attachments || body.data.additionalContents || body.data.assignments)) {
    const data = body.data as ItemData
    const nested = [...(data.additionalContents || []), ...(data.assignments || [])]
    const documents = [...(data.attachments || []), ...nested.flatMap(block => block.attachments || [])]
    const files = [...new Set(documents.flatMap(file => file.fileId ? [file.fileId] : []))]
    if (files.length) {
      if (!await hasLessonFiles(db, email, files)) {
        problem(400, 'Un fichier doit encore être transféré.')
      }
    }
  }
  return {
    item: await storeItem(db, email, id, body.baseRevision, body.deleted, body.data)
  }
})
